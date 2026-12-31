module TicketJourney
  # Award-only decisions are criterion-specific; never edit shared Periodic data.
  module DeveloperAwardReview
    def self.problem_rows(time, returns, owner_id:, first_day:, last_day:)
      tickets = time[:tickets]
      items = []
      add = lambda do |criterion, row, severity, reason|
        items << { criterion: criterion, issue_id: row[:id], subject: row[:subject], severity: severity, reason: reason }
      end
      tickets[:sets]['expected'].select { |row| row[:missing_weight] }.each do |row|
        add.call('delivery', row, 'Pending', 'Missing, hidden or unusable Complexity Weight (CW). Check the ticket field and its visibility.')
      end
      returns[:sets]['returns_open'].each do |row|
        next unless row[:return_count] >= 3 || row[:repeat_count] >= 2
        severity = row[:return_count] >= 4 || row[:repeat_count] >= 3 ? 'Escalate' : 'Review'
        add.call('quality', row, severity, "#{row[:return_count]} return incidents; #{row[:repeat_count]} legacy accumulated repeats. Review the recorded returns and decide whether to retain this ticket in Quality.")
      end
      time[:sets]['efficiency_excluded'].each do |row|
        reasons = []
        reasons << 'Missing, hidden or unusable CW' if row[:missing_weight]
        reasons << 'Missing or unusable estimated hours' unless row[:estimate]
        unless row[:time_allowed]
          reasons << 'Time entry access unavailable (cannot be waived)'
        else
          hours = TicketJourneyPeriodicTime.personal_hours(row, owner_id, first_day, last_day)
          reasons << 'Invalid or unavailable owner hours in the report period' if hours.nil?
        end
        add.call('efficiency', row, 'Pending', reasons.join('; ') + '.')
      end
      time[:sets]['owner_dtc_excluded'].each do |row|
        reason = if row[:owner_todo_on].nil?
          'No usable To-Do date for the current owner at the recorded completion. Check ownership and status history.'
        else
          'To-Do and completion dates do not establish a valid Last Owner DTC. Check ticket history.'
        end
        add.call('age', row, 'Pending', reason)
      end
      items
    end

    # Read-only V10HA acceptance preview. Legacy award-only exclusions are not
    # approved factual corrections under the new policy and must not carry over.
    # Until the historical census and baseline workflow are implemented, do not
    # substitute completed-only Last Owner DTC or declare a winner.
    def self.build_v10ha_preview(time, returns, owner_id:, first_day:, last_day:, scope_differences:, time_available:, quality_complete:)
      cohort = returns[:sets].fetch('returns_open')
      completed_ids = time[:tickets][:sets].fetch('completed').map { |row| row[:id] }.uniq.sort
      matched = cohort.map { |row| row[:id] }.uniq.sort == completed_ids
      gate = DeveloperAward.v10ha_quality_gate(cohort,
        complete: quality_complete && matched && !scope_differences.key?('returns'))
      raw = score(time, returns, DeveloperAward.v10ha_config, {}, scope_differences, time_available,
        v10ha_preview: true, quality_gate: gate, quality_complete: gate[:complete])
      problems = problem_rows(time, returns, owner_id: owner_id, first_day: first_day, last_day: last_day)
        .reject { |item| item[:criterion] == 'age' }
      problems.each { |item| item.merge!(actionable: false, applied: false, decision: nil) }
      flags = cohort.select { |row| row[:return_count] >= 3 || row[:repeat_count] >= 2 }
      pending_qa = problems.select { |item| item[:criterion] == 'quality' }
      raw.merge(raw: raw, review_items: problems, decision_history: [], exclusions: {}, flags: flags,
        escalated: flags.select { |row| row[:return_count] >= 4 || row[:repeat_count] >= 3 },
        pending_qa: pending_qa, pending_escalation: pending_qa.any? { |item| item[:severity] == 'Escalate' })
    end

    def self.build(time, returns, owner_id:, first_day:, last_day:, config:, history:, scope_differences:, time_available:)
      problems = problem_rows(time, returns, owner_id: owner_id, first_day: first_day, last_day: last_day)
      latest = history.sort_by(&:id).index_by { |decision| [decision.criterion, decision.issue_id] }
      problems.each do |item|
        key = item[:criterion]
        # Access gaps are not data exceptions and cannot be resolved by exclusion.
        item[:actionable] = scope_differences.empty? && (time_available || !%w[efficiency age].include?(key))
        item[:decision] = latest[[key, item[:issue_id]]]
        item[:applied] = item[:actionable] && item[:decision] && %w[exclude accept].include?(item[:decision].decision)
      end
      exclusions = problems.select { |item| item[:applied] && item[:decision].decision == 'exclude' }.group_by { |item| item[:criterion] }
      raw = score(time, returns, config, {}, scope_differences, time_available)
      adjusted = score(time, returns, config, exclusions, scope_differences, time_available)
      flags = returns[:sets]['returns_open'].select { |row| row[:return_count] >= 3 || row[:repeat_count] >= 2 }
      pending_qa = problems.select { |item| item[:criterion] == 'quality' && !item[:applied] }
      adjusted.merge(raw: raw, review_items: problems, decision_history: history, exclusions: exclusions,
        flags: flags, escalated: flags.select { |row| row[:return_count] >= 4 || row[:repeat_count] >= 3 },
        pending_qa: pending_qa, pending_escalation: pending_qa.any? { |item| item[:severity] == 'Escalate' })
    end

    def self.score(time, returns, config, exclusions, scope_differences, time_available,
                   v10ha_preview: false, quality_gate: nil, quality_complete: true)
      omit = lambda do |key, rows|
        ids = Array(exclusions[key]).map { |item| item[:issue_id] }.to_set
        rows.reject { |row| ids.include?(row[:id]) }
      end
      tickets = time[:tickets]
      expected_rows = omit.call('delivery', tickets[:sets]['expected'])
      completed_rows = omit.call('delivery', tickets[:sets]['completed'])
      expected, completed = [expected_rows, completed_rows].map { |rows| TicketJourneyPeriodicTickets.summary(rows) }
      quality_rows = omit.call('quality', returns[:sets]['returns_open'])
      quality = TicketJourneyPerformanceReturns.summarize(quality_rows)
      efficiency, age = time[:metrics].values_at('efficiency', 'owner_dtc')
      # Missing efficiency pairs and DTC rows already contribute no numeric
      # value. Exclusion can resolve their coverage check, not invent inputs.
      delivery_ratio = DeveloperAward.ratio(completed[:weight], expected[:weight])
      quality_ratio = DeveloperAward.ratio(quality[:sets]['returns_0'].size, quality[:population])
      actuals = { 'delivery' => delivery_ratio && delivery_ratio * 100, 'quality' => quality_ratio && quality_ratio * 100,
        'efficiency' => efficiency[:actual], 'age' => age[:actual] }
      unavailable = {}
      unavailable['delivery'] = 'Expected CW is incomplete or zero.' if expected[:missing_weight].positive? || !expected[:weight].positive?
      unavailable['quality'] = 'No completed expected tickets in the Quality cohort.' if quality[:population].zero?
      unavailable['efficiency'] = 'Time permission or paired expected-work coverage is incomplete.' if !time_available || omit.call('efficiency', time[:sets]['efficiency_excluded']).any? || efficiency[:actual].nil?
      unavailable['age'] = 'Last Owner DTC history is incomplete or no ticket was measured.' if omit.call('age', time[:sets]['owner_dtc_excluded']).any? || age[:actual].nil?
      if v10ha_preview
        # Periodic Efficiency deliberately uses its published paired subset.
        # Missing estimated-hour pairs are not automatically an award exclusion.
        # Permission gaps are still not waived.
        unavailable.delete('efficiency') if time_available && efficiency[:actual] &&
          time[:sets]['efficiency_excluded'].none? { |row| !row[:time_allowed] }
        unavailable['quality'] = 'Quality cohort or return-history coverage not verified.' unless quality_complete
        actuals['age'] = nil
        age = { actual: nil, rows: [] }
        unavailable['age'] = 'V10HA historical Net Ticket Age census and ledger are not implemented yet.'
      end
      { 'delivery' => 'tickets', 'quality' => 'returns', 'efficiency' => 'time', 'age' => 'time' }.each do |criterion, tab|
        next unless scope_differences.key?(tab)
        unavailable[criterion] = ["Project scope differs from Periodic #{tab.titleize}; input is partial.", unavailable[criterion]].compact.join(' ')
      end
      DeveloperAward.score(actuals, config, delivered_count: completed[:count], unavailable: unavailable, quality_gate: quality_gate).merge(
        expected: expected, completed: completed, returns: quality, efficiency: efficiency, age: age,
        evidence: { 'delivery' => expected_rows, 'quality' => quality_rows, 'efficiency' => efficiency[:rows], 'age' => age[:rows] },
        completed_ids: completed_rows.map { |row| row[:id] }, first_pass_ids: quality[:sets]['returns_0'].map { |row| row[:id] })
    end
  end
end
