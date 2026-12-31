require 'date'
require 'set'

module TicketJourney
  # V10HA only. The ordinary Periodic current-owner/current-due-date rules are
  # not changed. The ledger reconstructs the historical state from journal
  # details, with every multi-field journal treated as one atomic boundary.
  module DeveloperAwardAge
    TODO = '33'.freeze
    PENDING = '34'.freeze
    HOLD = '11'.freeze
    FIELDS = { ['cf', '57'] => :owner, ['attr', 'status_id'] => :status,
      ['attr', 'due_date'] => :due }.freeze
    WORK_ROLES = %i[in_progress feedback review ready_merge final_check].freeze

    def self.mapping_valid?(statuses)
      { TODO => 'To-Do', PENDING => 'Pending', HOLD => 'On-Hold' }.all? do |id, name|
        statuses[id]&.name.to_s.strip == name
      end
    end

    def self.local_day(value)
      value.in_time_zone.to_date
    end

    def self.normalize(field, value)
      string = value.to_s.strip
      return nil if string.empty?
      field == :due ? Date.iso8601(string) : string
    end

    class Timeline
      attr_reader :initial, :events, :error, :created_at

      def initialize(created_at:, current:, history:, statuses:)
        @created_at = created_at
        @statuses = statuses
        @events = []
        state = current.transform_keys(&:to_sym).to_h { |key, value| [key, DeveloperAwardAge.normalize(key, value)] }
        # Reverse from the real current state, including changes AFTER RED.
        history.sort_by { |journal| [journal.created_on, journal.id] }.reverse_each do |journal|
          details = journal.details.filter_map do |detail|
            field = FIELDS[[detail.property.to_s, detail.prop_key.to_s]]
            [field, detail] if field
          end
          next if details.empty?
          if journal.created_on < created_at
            @error = 'Journal precedes issue creation.'
            return
          end
          after = state.dup
          details.reverse_each do |field, detail|
            old = DeveloperAwardAge.normalize(field, detail.old_value)
            new_value = DeveloperAwardAge.normalize(field, detail.value)
            unless state[field] == new_value
              @error = "Discontinuous #{field} history at journal ##{journal.id}."
              return
            end
            state[field] = old
          end
          @events.unshift({ id: journal.id, at: journal.created_on, before: state.dup, after: after })
        end
        @initial = state.dup
      rescue Date::Error
        @error = 'Invalid historical due date.'
      end

      # Missing status definitions do not invalidate a continuous ID replay.
      # Validate the endpoint and relevant final tenure separately, and retain
      # the original journal references without inventing a status mapping.
      def unknown_statuses(cutoff, endpoint_id: nil, owner: nil)
        chain = through(cutoff, endpoint_id: endpoint_id)
        transfer = owner && chain.reverse.find { |event| event[:before][:owner] != event[:after][:owner] && event[:after][:owner] == owner }
        chain = chain.drop_while { |event| event[:id] != transfer[:id] } if transfer
        points = chain.flat_map do |event|
          [event[:before][:status], event[:after][:status]].uniq.map { |id| [id, event[:id]] }
        end
        points << [initial[:status], nil] unless transfer
        points.reject { |id, _journal| @statuses.key?(id) }.group_by(&:first).map do |id, entries|
          { status_id: id, journal_ids: entries.filter_map(&:last).uniq }
        end
      end

      def role(status_id)
        TicketJourney::ReturnCount.status_role(@statuses[status_id]&.name)
      end

      def through(cutoff, endpoint_id: nil)
        events.take_while do |event|
          event[:at] < cutoff || (event[:at] == cutoff && (!endpoint_id || event[:id] <= endpoint_id))
        end
      end

      def state_at(cutoff, endpoint_id: nil)
        selected = through(cutoff, endpoint_id: endpoint_id)
        selected.last&.fetch(:after) || initial
      end

      def completion(first_day, last_day, cutoff)
        through(cutoff).reverse.find do |event|
          role(event[:before][:status]) != :done && role(event[:after][:status]) == :done &&
            DeveloperAwardAge.local_day(event[:at]).between?(first_day, last_day)
        end
      end

      def anchor(cutoff, owner, endpoint_id: nil)
        chain = through(cutoff, endpoint_id: endpoint_id)
        return unless state_at(cutoff, endpoint_id: endpoint_id)[:owner] == owner
        transfer = chain.reverse.find { |event| event[:before][:owner] != event[:after][:owner] && event[:after][:owner] == owner }
        tenure = transfer ? chain.drop_while { |event| event[:id] != transfer[:id] } : chain
        # Creation/transfer already in To-Do establishes the opening; later
        # returns to To-Do (including after a hold) must not restart the clock.
        return opening('P2', created_at, nil) if !transfer && initial[:owner] == owner && initial[:status] == TODO
        if transfer && transfer[:before][:status] == TODO && transfer[:after][:status] == TODO && transfer[:before][:owner]
          return opening('P3', transfer[:at], transfer[:id])
        end
        first_todo = tenure.find do |event|
          event[:after][:owner] == owner && event[:after][:status] == TODO && event[:before][:status] != TODO
        end
        return opening('P1', first_todo[:at], first_todo[:id]) if first_todo
        if transfer && transfer[:after][:status] == PENDING && transfer[:before][:status] != HOLD
          return opening('D1', transfer[:at], transfer[:id])
        end
        # D2 needs affirmative scheduling AND work evidence. A due date alone,
        # Assignee, logged hours or release from hold are never sufficient.
        # Scheduling can be recorded at the opening boundary, or in a separate
        # contemporaneous journal before the first work transition. Never use
        # a later retrospective due-date edit to manufacture an opening.
        scheduled_at_opening = if transfer
          transfer[:after][:due] && transfer[:before][:due] != transfer[:after][:due] && transfer[:before][:status] != HOLD
        else
          initial[:owner] == owner && initial[:due] && initial[:status] != HOLD
        end
        work_index = tenure.index do |event|
          event[:after][:owner] == owner && event[:before][:status] != event[:after][:status] &&
            WORK_ROLES.include?(role(event[:after][:status])) && (!transfer || event[:id] != transfer[:id])
        end
        return unless work_index
        work = tenure[work_index]
        schedule = nil
        unless scheduled_at_opening
          opening_state = transfer ? transfer[:after] : initial
          opening_day = DeveloperAwardAge.local_day(transfer ? transfer[:at] : created_at)
          return if transfer && transfer[:before][:status] == HOLD
          return if opening_state[:status] == HOLD || (WORK_ROLES + [:done]).include?(role(opening_state[:status]))
          # Only same-day scheduling in the uninterrupted tenure, before any
          # work/hold boundary. Do not treat an unchanged inherited date as
          # evidence of a new scheduling commitment.
          prefix = tenure.take(work_index).reject { |event| transfer && event[:id] == transfer[:id] }
          schedule = prefix.take_while do |event|
            DeveloperAwardAge.local_day(event[:at]) == opening_day &&
              event[:before][:owner] == owner && event[:after][:owner] == owner &&
              [event[:before][:status], event[:after][:status]].none? { |id| id == HOLD || (WORK_ROLES + [:done]).include?(role(id)) }
          end.find { |event| event[:after][:due] && event[:before][:due] != event[:after][:due] }
          return unless schedule && work[:before][:due]
          return unless prefix.drop_while { |event| event[:id] != schedule[:id] }.all? { |event| event[:after][:due] }
        end
        progress = tenure.drop(work_index + 1).find do |event|
          event[:after][:owner] == owner && event[:before][:status] != event[:after][:status] &&
            (WORK_ROLES + [:done]).include?(role(event[:after][:status]))
        end
        return unless progress
        evidence = [schedule&.fetch(:id), work[:id], progress[:id]].compact
        opening('D2', transfer ? transfer[:at] : created_at, transfer&.fetch(:id), evidence)
          .merge(scheduling_journal_id: schedule ? schedule[:id] : transfer&.fetch(:id))
      end

      def opening(rule, at, journal_id, corroboration = [])
        { rule: rule, at: at, journal_id: journal_id, corroboration: corroboration }
      end

      def hold_intervals(cutoff, endpoint_id: nil)
        opened = initial[:status] == HOLD ? { at: created_at, id: nil } : nil
        intervals = []
        through(cutoff, endpoint_id: endpoint_id).each do |event|
          before, after = event.values_at(:before, :after)
          if before[:status] != HOLD && after[:status] == HOLD
            opened = event
          elsif before[:status] == HOLD && after[:status] != HOLD
            intervals << { start: opened[:at], finish: event[:at], entry_id: opened[:id], exit_id: event[:id] }
            opened = nil
          end
        end
        intervals << { start: opened[:at], finish: cutoff, entry_id: opened[:id], exit_id: nil } if opened
        intervals
      end

      def measure(opening, cutoff, endpoint_id: nil)
        start_day, end_day = [opening[:at], cutoff].map { |at| DeveloperAwardAge.local_day(at) }
        return if opening[:at] > cutoff || start_day > end_day
        all_holds = hold_intervals(cutoff, endpoint_id: endpoint_id)
        clipped = all_holds.filter_map do |interval|
          first = [DeveloperAwardAge.local_day(interval[:start]), start_day].max
          last = [DeveloperAwardAge.local_day(interval[:finish]), end_day].min
          interval.merge(start_day: first, end_day: last) if last > first
        end
        merged = []
        clipped.sort_by { |interval| interval[:start_day] }.each do |interval|
          first, last = interval.values_at(:start_day, :end_day)
          if merged.any? && first <= merged.last[1]
            merged.last[1] = [merged.last[1], last].max
          else
            merged << [first, last]
          end
        end
        gross = (end_day - start_day).to_i
        held = merged.sum { |first, last| (last - first).to_i }
        { start: start_day, endpoint: end_day, gross: gross, hold: held, net: gross - held,
          holds: clipped, hold_history: all_holds, hold_union: merged }
      end
    end

    # Candidate census is collected in scoped batches, separately from the
    # current-owner Periodic selection. Only compact ledger rows survive.
    class Census
      attr_reader :historical_owners, :hidden_field_project_ids

      def initialize(first_day:, last_day:, owner_ids:, statuses:, complete:)
        @first_day, @last_day = first_day, last_day
        @cutoff = last_day.in_time_zone.end_of_day
        @selected = owner_ids.map(&:to_s).to_set
        @statuses = statuses
        @mapping_valid = DeveloperAwardAge.mapping_valid?(statuses)
        @complete = complete && @mapping_valid
        @ledger = Hash.new { |hash, key| hash[key] = [] }
        @source_ids = Hash.new { |hash, key| hash[key] = [] }
        @historical_owners = Set.new
        @hidden_fields = 0
        @hidden_field_project_ids = Set.new
      end

      def add(issue, values, history)
        field = values.find { |value| value.custom_field.id == 57 }
        unless field
          # Never inspect or disclose hidden CF57 history.
          @hidden_fields += 1
          @hidden_field_project_ids << issue.project_id
          return
        end
        current = field.value.to_s.strip
        possible = [current] + history.flat_map do |journal|
          journal.details.select { |detail| detail.property == 'cf' && detail.prop_key == '57' }
            .flat_map { |detail| [detail.old_value.to_s, detail.value.to_s] }
        end
        owners = possible.uniq.select { |owner| @selected.include?(owner) }
        return if owners.empty?
        @historical_owners.merge(owners)
        row = { id: issue.id, subject: issue.subject, project_id: issue.project_id, tracker: issue.tracker.name,
          current_owner: current, current_status: issue.status_id.to_s, current_due: issue.due_date }
        unless @mapping_valid
          owners.each { |owner| @ledger[owner] << row.merge(owner: owner, cohort: 'Unresolved membership', reason: 'Configured To-Do/Pending/On-Hold status IDs do not match the approved mapping.') }
          return
        end
        timeline = Timeline.new(created_at: issue.created_on, current: { owner: current, status: issue.status_id, due: issue.due_date },
          history: history, statuses: @statuses)
        if timeline.error
          owners.each { |owner| @ledger[owner] << row.merge(owner: owner, cohort: 'Unresolved membership', reason: timeline.error) }
          return
        end
        red_state = timeline.state_at(@cutoff)
        historical_unknowns = timeline.unknown_statuses(@cutoff)
        unless @statuses.key?(red_state[:status])
          owners.each do |owner|
            @ledger[owner] << row.merge(owner: owner, cohort: 'Unresolved membership', historical_status: red_state[:status],
              unknown_statuses: historical_unknowns, reason: unknown_status_reason(historical_unknowns, 'Unknown status at report end'))
          end
          return
        end
        # Reuse the exact Periodic completion population, including Other Done.
        periodic = TicketJourneyPeriodicTickets.row(issue, @first_day, @last_day, @statuses, history, values, current)
        completed = periodic && TicketJourneyPeriodicTickets.delivered?(periodic, @first_day, @last_day) &&
          !TicketJourneyPeriodicTickets.excluded?(periodic)
        @source_ids[current] << issue.id if completed
        end_event = completed ? timeline.completion(@first_day, @last_day, @cutoff) : nil
        if completed && (!end_event || DeveloperAwardAge.local_day(end_event[:at]) != periodic[:delivered_at])
          owners.each { |owner| @ledger[owner] << row.merge(owner: owner, cohort: 'Unresolved membership', reason: 'Periodic completion could not be reconciled.') }
          return
        end
        endpoint = end_event ? end_event[:at] : @cutoff
        endpoint_id = end_event&.fetch(:id)
        state = timeline.state_at(endpoint, endpoint_id: endpoint_id)
        owner = state[:owner]
        if completed && owner.nil?
          owners.each { |candidate| @ledger[candidate] << row.merge(owner: candidate, cohort: 'Unresolved membership', reason: 'Qualifying completion has no historical Ticket Owner at its endpoint.') }
          return
        end
        if completed && owner != current && @selected.include?(current)
          @ledger[current] << row.merge(owner: current, cohort: 'Reattributed excluded', endpoint: DeveloperAwardAge.local_day(endpoint),
            effective_due: state[:due], historical_status: state[:status], completion_journal_id: endpoint_id,
            reason: "Historical completion is attributed to CF57 ##{owner} at the endpoint, not the current owner.")
        end
        return unless @selected.include?(owner)
        cohort = if completed
          'Completed'
        elsif state[:status] == PENDING && state[:due]&.between?(@first_day, @last_day)
          'Pending at RED'
        elsif state[:status] == HOLD && state[:due]&.between?(@first_day, @last_day)
          'On-Hold excluded'
        elsif [PENDING, HOLD].include?(state[:status]) && state[:due].nil?
          'Unscheduled excluded'
        end
        unless cohort
          if historical_unknowns.any?
            @ledger[owner] << row.merge(owner: owner, cohort: 'Outside reporting cohort excluded', effective_due: state[:due],
              historical_status: state[:status], endpoint: DeveloperAwardAge.local_day(endpoint), unknown_statuses: historical_unknowns,
              reason: 'Historical status mapping unavailable, but ticket is outside the reporting cohort.')
          end
          return
        end
        row.merge!(owner: owner, cohort: cohort, effective_due: state[:due], historical_status: state[:status],
          endpoint: DeveloperAwardAge.local_day(endpoint), endpoint_at: endpoint, completion_journal_id: endpoint_id,
          due_history: timeline.events.filter_map do |event|
            if event[:before][:due] != event[:after][:due]
              [event[:id], DeveloperAwardAge.local_day(event[:at]), event[:before][:due], event[:after][:due]]
            end
          end)
        if cohort.end_with?('excluded')
          row[:unknown_statuses] = historical_unknowns if historical_unknowns.any?
          row[:reason] = cohort == 'On-Hold excluded' ? 'On-Hold at RED.' : 'No effective due date at RED.'
        else
          relevant_unknowns = timeline.unknown_statuses(endpoint, endpoint_id: endpoint_id, owner: owner)
          row[:unknown_statuses] = historical_unknowns if historical_unknowns.any?
          if relevant_unknowns.any?
            row[:reason] = unknown_status_reason(relevant_unknowns, 'Unknown status in final owner tenure')
          else
            opening = timeline.anchor(endpoint, owner, endpoint_id: endpoint_id)
            measurement = opening && timeline.measure(opening, endpoint, endpoint_id: endpoint_id)
            if measurement
              row.merge!(measurement).merge!(rule: opening[:rule], start_at: opening[:at], start_journal_id: opening[:journal_id], corroboration: opening[:corroboration], scheduling_journal_id: opening[:scheduling_journal_id])
            else
              row[:reason] = 'No verified P1-P3/D1-D2 opening or invalid owner interval.'
            end
          end
        end
        @ledger[owner] << row
      end

      def unknown_status_reason(evidence, prefix)
        "#{prefix}: #{evidence.map { |entry| "ID #{entry[:status_id] || '(blank)'}" }.join(', ')}. Verify the historical mapping; do not edit the journal."
      end

      def report(owner_id, time)
        ledger = @ledger[owner_id.to_s].map(&:dup)
        source = time[:tickets][:sets].fetch('actual')
        matched = source.map { |row| row[:id] }.uniq.sort == @source_ids[owner_id.to_s].uniq.sort
        dtc = time[:metrics].fetch('owner_dtc')[:rows].to_h { |row| [row[:id], row] }
        ledger.each do |row|
          next unless row[:cohort] == 'Completed' && row[:current_owner] == owner_id.to_s
          period_row = dtc[row[:id]]
          next unless period_row
          row[:periodic_dtc_start] = period_row[:owner_todo_on]
          if row[:start] && row[:periodic_dtc_start] && row[:start] != row[:periodic_dtc_start]
            row[:reason] = 'Opening differs from recorded Periodic Last Owner DTC anchor.'
            row.delete(:net)
          end
        end
        eligible = ledger.select { |row| ['Completed', 'Pending at RED'].include?(row[:cohort]) }
        measured = eligible.select { |row| !row[:net].nil? }
        unresolved = ledger.select do |row|
          row[:cohort] == 'Unresolved membership' || (['Completed', 'Pending at RED'].include?(row[:cohort]) && row[:net].nil?)
        end
        complete = @complete && @hidden_fields.zero? && matched && unresolved.empty? && eligible.any?
        mean = Rational(measured.sum { |row| row[:net] }, measured.size) if measured.any?
        { actual: complete ? mean : nil, measured_mean: mean, rows: measured, ledger: ledger,
          eligible_count: eligible.size, completed_count: eligible.count { |row| row[:cohort] == 'Completed' },
          pending_count: eligible.count { |row| row[:cohort] == 'Pending at RED' },
          hold_excluded: ledger.count { |row| row[:cohort] == 'On-Hold excluded' }, unresolved_count: unresolved.size,
          gross: measured.sum { |row| row[:gross] }, hold: measured.sum { |row| row[:hold] }, net: measured.sum { |row| row[:net] },
          complete: complete, source_matched: matched, hidden_fields: @hidden_fields,
          reason: complete ? nil : 'Net Ticket Age requires a complete, nonempty, reconciled historical census and verified openings/holds.' }
      end
    end
  end
end
