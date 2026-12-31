module TicketJourney
  # Award-only informational streak. It never changes Return Count, the legacy
  # accumulated-repeat alerts, or V10HA eligibility. Only a recorded direct
  # forward gate transition is treated as a pass; ambiguous shortcuts are unknown.
  module DeveloperAwardStreak
    def self.for_issue(issue, history, statuses, last_day)
      family = TicketJourneyController::TRACKER_FAMILY_DEFINITIONS.find do |_key, definition|
        definition[:tracker_names].include?(issue.tracker.name)
      end&.first || :internal
      cutoff = last_day.in_time_zone.end_of_day
      transitions = history.select { |journal| journal.created_on <= cutoff }
        .sort_by { |journal| [journal.created_on, journal.id] }.flat_map do |journal|
          journal.details.filter_map do |detail|
            next unless detail.property == 'attr' && detail.prop_key == 'status_id'
            { journal_id: journal.id, journal_detail_id: detail.id, at: journal.created_on,
              from_status: statuses[detail.old_value.to_s]&.name, to_status: statuses[detail.value.to_s]&.name }
          end
        end
      calculate(family, transitions)
    end

    def self.calculate(family, transitions)
      keys = TicketJourneyController::FAMILY_COUNTER_KEYS.fetch(family, [])
      state = keys.to_h { |key| [key, { current: 0, maximum: 0, returns: [], passes: [], unknown: false }] }
      roles = TicketJourney::ReturnCount::COUNTER_ROLES
      recorded = TicketJourney::ReturnCount.events(family, transitions)
        .to_h { |event| [[event[:journal_id], event[:journal_detail_id]], event[:counter_key]] }
      transitions.each do |transition|
        from = TicketJourney::ReturnCount.status_role(transition[:from_status])
        to = TicketJourney::ReturnCount.status_role(transition[:to_status])
        key = recorded[[transition[:journal_id], transition[:journal_detail_id]]]
        if key
          item = state.fetch(key)
          item[:current] += 1
          item[:maximum] = [item[:maximum], item[:current]].max
          item[:returns] << transition[:journal_id]
          # Done / Closed is the last gate: no explicit successful exit has
          # been defined. Do not assert its reset behavior on multiple returns.
          item[:unknown] = true if key == :C5 && item[:returns].size > 1
          next
        end
        gate = roles.key(from)
        next unless state.key?(gate) && from != to
        following = keys[keys.index(gate) + 1]
        item = state.fetch(gate)
        if following && to == roles[following]
          item[:current] = 0
          item[:passes] << transition[:journal_id]
        elsif item[:returns].any? && (to == :unknown || keys.drop(keys.index(gate) + 1).any? { |next_gate| roles[next_gate] == to })
          item[:unknown] = true
        end
      end
      state.each_value do |item|
        if item[:unknown]
          item[:current] = nil
          item[:maximum] = nil
        end
      end
      state
    end
  end
end
