# Hadi-confirmed Part 1 populations. Keep business decisions here, not in views.
# Current owner/due/weight/priority/status; historical boundaries and event dates.
class TicketJourneyPeriodicTickets
  EXCLUDED_STATUSES = ['Archived', 'Ongoing', 'On-Hold'].freeze
  HOTFIX_PRIORITY = 'Immediate/Hot Fix'.freeze
  LABELS = {
    'matching' => 'Matching Tickets',
    'deadline_missed' => 'Overdue at Report End Date',
    'beginning' => 'Debt at RSD', 'planned' => 'Planned Assigned Tasks',
    'hotfix' => 'Assigned Hotfixes', 'expected' => 'Expected Total',
    'completed' => 'Completed from Expectation', 'other' => 'Other Done Tickets (Not Expected)',
    'actual' => 'Total Actual Done', 'debt' => 'Debt at RED', 'still_open' => 'Still Open Now',
    'missing_weight' => 'Tickets Without Usable Complexity Weight',
    'missing_assignment' => 'Tickets Without Recorded Assignment to Current Owner by RED',
    'missing_todo' => 'Tickets Without Recorded To-Do for Current Owner by RED',
    'missing_due' => 'Tickets Without Due Dates',
    'missing_completion' => 'Done Tickets Without Recorded Completion Dates',
    'excluded' => 'Tickets Excluded by Current Status',
    'excluded_during_period' => 'Expected Tickets Excluded by a Status Change During the Period',
    'archived_on_hold_period' => 'Tickets Archived or On-Hold During the Period',
    'extraordinary' => 'Extraordinary Tickets',
    'newly_assigned' => 'Scheduled Tickets Entering To-Do During the Period',
    'earlier_assigned' => 'Scheduled Tickets Entering To-Do Before the Period',
    'extra_other' => 'Other Done — Extra Work', 'unplanned_other' => 'Other Done — Unplanned Work',
    'trend_expected' => 'Cumulative Expected Work', 'trend_completed' => 'Cumulative Completed Expected Work',
    'trend_completed_with_other' => 'Cumulative Completed Expected Work and Other Done',
    'completed_beginning' => 'Completed Beginning Debt', 'completed_planned' => 'Completed Planned Tasks',
    'completed_hotfix' => 'Completed Assigned Hotfixes',
    'unfinished_planned' => 'Unfinished Planned Assigned Tasks',
    'unfinished_hotfix' => 'Unfinished Assigned Hotfixes',
    'actual_deviation' => 'Total Actual Done Deviation — Unfinished Expected Work and Other Done'
  }.freeze

  DEVIATION_METRICS = {
    'beginning' => 'beginning', 'planned' => 'unfinished_planned',
    'hotfix' => 'unfinished_hotfix', 'expected' => 'debt', 'other' => 'other',
    'actual' => 'actual_deviation', 'debt' => 'debt', 'still_open' => 'still_open'
  }.freeze

  # Future owner/status/due edits are needed for current-tenure responsibility
  # and extraordinary-ticket diagnostics, without restoring old due dates.
  def self.history_for(ids, last_day, include_return_reason: false, include_start_date: false)
    result = Hash.new { |hash, id| hash[id] = [] }
    journals = {}
    attributes = %w[status_id due_date]
    attributes << 'start_date' if include_start_date
    scope = JournalDetail.joins(:journal)
      .where(journals: { journalized_type: 'Issue', journalized_id: ids })
      .where("(journal_details.property = ? AND journal_details.prop_key IN (?)) OR (journal_details.property = ? AND journal_details.prop_key = ?)",
        'attr', attributes, 'cf', '57')
    if include_return_reason
      reasons = JournalDetail.joins(:journal)
        .where(journals: { journalized_type: 'Issue', journalized_id: ids }, property: 'cf', prop_key: '66')
      scope = scope.or(reasons)
    end
    scope.order('journals.created_on', 'journals.id', 'journal_details.id')
      .pluck('journals.journalized_id', 'journals.id', 'journals.created_on', 'journal_details.property',
        'journal_details.prop_key', 'journal_details.old_value', 'journal_details.value', 'journal_details.id')
      .each do |issue_id, journal_id, at, property, key, old_value, value, detail_id|
        journal = journals[journal_id] ||= begin
          entry = TicketJourneyPerformance::HistoryJournal.new(journal_id, at, [])
          result[issue_id] << entry
          entry
        end
        journal.details << TicketJourneyPerformance::HistoryDetail.new(property, key, old_value, value, detail_id)
      end
    TicketJourneyReturnReasonAssignment.attach(result) if include_return_reason
    result
  end

  def self.current_status(row)
    row.fetch(:current_status_name, row[:status_name])
  end

  def self.excluded?(row)
    EXCLUDED_STATUSES.include?(current_status(row))
  end

  def self.delivered?(row, first_day, last_day)
    row[:done] && row.fetch(:current_done, row[:done]) && row[:delivered_at]&.between?(first_day, last_day)
  end

  # A To-Do entry belongs to the owner after all changes in that journal.
  # Reassignment ends the previous tenure, even if the ticket later returns.
  # No initial status or missing transition is invented from ticket creation.
  def self.responsibility(history, owner_id, statuses, first_day, last_day)
    ordered = history.sort_by { |entry| [entry.created_on, entry.id] }
    owner_change = ordered.flat_map(&:details).find { |detail| detail.property == 'cf' && detail.prop_key == '57' && detail.old_value.to_s != detail.value.to_s }
    owner = owner_change ? owner_change.old_value.to_s : owner_id.to_s
    todo_on = nil
    todo_count = 0
    reasons = []
    excluded_during = false
    ordered.each do |entry|
      entry.details.each do |detail|
        next if detail.old_value.to_s == detail.value.to_s
        if detail.property == 'cf' && detail.prop_key == '57'
          reasons << 'Ticket Owner changed' if detail.old_value.present?
          owner = detail.value.to_s
          todo_on = nil
        elsif detail.property == 'attr' && detail.prop_key == 'due_date'
          reasons << 'Due date changed' if detail.old_value.present?
        end
      end
      entry.details.each do |detail|
        next unless detail.property == 'attr' && detail.prop_key == 'status_id' && detail.old_value.to_s != detail.value.to_s
        old_name = statuses[detail.old_value.to_s]&.name.to_s.strip
        name = statuses[detail.value.to_s]&.name.to_s.strip
        if name == 'To-Do'
          todo_count += 1
          todo_on = entry.created_on.in_time_zone.to_date if owner == owner_id.to_s && entry.created_on <= last_day.in_time_zone.end_of_day
        end
        reasons << 'Reopened after Done / Closed' if old_name == 'Done / Closed' && name != old_name
        excluded_during ||= EXCLUDED_STATUSES.include?(name) && entry.created_on.in_time_zone.to_date.between?(first_day, last_day)
      end
    end
    reasons << 'Repeated To-Do entry' if todo_count > 1
    { todo_on: todo_on, extraordinary_reasons: reasons.uniq, excluded_during_period: excluded_during }
  end

  def self.assignment_date(history, owner_id, last_day)
    history.select { |entry| entry.created_on <= last_day.in_time_zone.end_of_day }
      .select do |entry|
        entry.details.any? do |detail|
          detail.property == 'cf' && detail.prop_key == '57' &&
            detail.value.to_s == owner_id && detail.old_value.to_s != owner_id
        end
      end.max_by { |entry| [entry.created_on, entry.id] }&.created_on&.in_time_zone&.to_date
  end

  def self.row(issue, first_day, last_day, statuses, history, values, owner_id)
    ending = TicketJourneyPerformance.snapshot(issue, last_day, statuses,
      history: history, visible_values: values, owner_value: owner_id)
    return unless ending

    beginning = TicketJourneyPerformance.snapshot(issue, first_day - 1, statuses,
      history: history, visible_values: values, owner_value: owner_id)
    current_status = statuses[issue.status_id.to_s]&.name.to_s.strip
    diagnostic = responsibility(history, owner_id, statuses, first_day, last_day)
    if ending[:done] && current_status != 'Done / Closed'
      diagnostic[:extraordinary_reasons] |= ['No longer Done / Closed']
    end
    audit_statuses = ['Archived', 'On-Hold']
    archived_on_hold = [beginning, ending].compact.any? { |snapshot| audit_statuses.include?(snapshot[:status_name]) }
    archived_on_hold ||= history.any? do |entry|
      entry.created_on.in_time_zone.to_date.between?(first_day, last_day) && entry.details.any? do |detail|
        detail.property == 'attr' && detail.prop_key == 'status_id' &&
          [detail.old_value, detail.value].any? { |id| audit_statuses.include?(statuses[id.to_s]&.name.to_s.strip) }
      end
    end
    ending.merge(diagnostic).merge(
      beginning_open: beginning && beginning[:open],
      closed_before: beginning && !beginning[:open],
      assigned_on: assignment_date(history, owner_id, last_day),
      hotfix: issue.priority&.name.to_s.strip == HOTFIX_PRIORITY,
      current_open: statuses[issue.status_id.to_s] && !statuses[issue.status_id.to_s].is_closed,
      current_done: current_status == 'Done / Closed', current_status_name: current_status,
      archived_on_hold_period: archived_on_hold,
      project_id: issue.project_id, project_name: issue.project.name,
      tracker_name: issue.tracker.name, subject: issue.subject
    )
  end

  def self.category(row, first_day, last_day)
    return 'beginning' if row[:beginning_open] && row[:due] && row[:due] < first_day
    return if row[:closed_before]
    return 'hotfix' if row[:hotfix] && row[:todo_on]&.between?(first_day, last_day) && row[:due] && row[:due] <= last_day
    return 'planned' if row[:due]&.between?(first_day, last_day)
  end

  def self.expected_date(row, first_day, last_day)
    return first_day if row[:category] == 'beginning'
    # Missing dates never acquire a creation/assignment-date substitute.
    [row[:due], first_day].max
  end

  def self.calculate(rows, first_day, last_day, with_trends: true, include_all_statuses: false, deadline_reporting: false)
    rows = rows.uniq { |row| row[:id] }
    excluded, eligible = rows.partition { |row| !include_all_statuses && excluded?(row) }
    eligible = eligible.map do |row|
      item = row.merge(category: category(row, first_day, last_day))
      item.merge(expected_on: item[:category] ? expected_date(item, first_day, last_day) : nil)
    end
    expected, outside = eligible.partition { |row| row[:category] }
    delivered = ->(row) { delivered?(row, first_day, last_day) }
    completed, debt = expected.partition(&delivered)
    other = outside.select(&delivered)
    relevant = (expected + completed + other).uniq { |row| row[:id] }
    sets = {
      'beginning' => expected.select { |row| row[:category] == 'beginning' },
      'planned' => expected.select { |row| row[:category] == 'planned' },
      'hotfix' => expected.select { |row| row[:category] == 'hotfix' },
      'expected' => expected, 'completed' => completed, 'other' => other,
      'actual' => completed + other, 'debt' => debt,
      'still_open' => debt.select { |row| row[:current_open] },
      'missing_weight' => relevant.select { |row| row[:missing_weight] },
      'missing_assignment' => eligible.select { |row| row[:assigned_on].nil? },
      'missing_todo' => eligible.select { |row| row[:todo_on].nil? },
      'missing_due' => eligible.select { |row| row[:due].nil? },
      'missing_completion' => eligible.select { |row| row[:done] && row[:delivered_at].nil? },
      'excluded' => excluded,
      'excluded_during_period' => excluded.select { |row| row[:excluded_during_period] && category(row, first_day, last_day) },
      'archived_on_hold_period' => rows.select { |row| row[:archived_on_hold_period] },
      'extraordinary' => rows.select { |row| Array(row[:extraordinary_reasons]).any? },
      'newly_assigned' => expected.select { |row| row[:due]&.between?(first_day, last_day) && row[:todo_on]&.between?(first_day, last_day) },
      'earlier_assigned' => expected.select { |row| row[:due]&.between?(first_day, last_day) && row[:todo_on] && row[:todo_on] < first_day }
    }
    extra_owners = expected.group_by { |row| row[:owner_id] }.keys.reject { |owner| debt.any? { |row| row[:owner_id] == owner } }
    sets['extra_other'], sets['unplanned_other'] = other.partition { |row| extra_owners.include?(row[:owner_id]) }
    %w[beginning planned hotfix].each do |key|
      sets["completed_#{key}"] = completed.select { |row| row[:category] == key }
    end
    %w[planned hotfix].each do |key|
      sets["unfinished_#{key}"] = debt.select { |row| row[:category] == key }
    end
    sets['actual_deviation'] = debt + other
    sets['matching'] = rows if include_all_statuses
    if deadline_reporting
      cutoff = TicketJourneyPerformance.deadline_cutoff(last_day)
      sets['deadline_missed'] = rows.select do |row|
        row[:open] && row[:due] && row[:due] <= cutoff &&
          !TicketJourneyPerformance::OPEN_EXCLUDED_STATUSES.include?(row[:status_name])
      end
    end
    { sets: sets, summaries: sets.transform_values { |items| summary(items) },
      trends: with_trends ? trend_dates(first_day, last_day).map { |day| trend_point(sets, day) } : [] }
  end

  def self.summary(rows)
    { count: rows.size, weight: TicketJourneyPerformance.weight(rows),
      missing_weight: rows.count { |row| row[:missing_weight] } }
  end

  def self.deviation(plan, actual, direction = :actual_minus_plan)
    value = direction == :plan_minus_actual ? plan - actual : actual - plan
    { value: value, percent: plan.positive? ? value * 100.0 / plan : nil }
  end

  def self.metric_rows(report, measure)
    sets = report[:sets]
    amount = ->(items) { measure == :count ? items.size : TicketJourneyPerformance.weight(items) }
    rows = %w[beginning planned hotfix].map do |key|
      actual = key == 'beginning' ? amount.call(sets[key]) : amount.call(sets["completed_#{key}"])
      plan = key == 'beginning' ? 0 : amount.call(sets[key])
      [key, plan, actual, key == 'beginning' ? :plan_minus_actual : :actual_minus_plan]
    end
    rows += [['expected', amount.call(sets['expected']), amount.call(sets['completed']), :actual_minus_plan],
      ['other', 0, amount.call(sets['other']), :plan_minus_actual],
      ['actual', amount.call(sets['expected']), amount.call(sets['actual']), :actual_minus_plan],
      ['debt', 0, amount.call(sets['debt']), :plan_minus_actual],
      ['still_open', 0, amount.call(sets['still_open']), :plan_minus_actual]]
    rows.map do |key, plan, actual, direction|
      comparison_actual = actual
      if key == 'actual' && amount.call(sets['completed']) != plan
        comparison_actual = [actual, plan].min
      end
      { key: key, plan: plan, actual: actual, deviation: deviation(plan, comparison_actual, direction), direction: direction }
    end
  end

  # Monday-based weeks, with opening and partial first/last points. For long
  # periods use month ends to bound graph size; exact daily event dates still apply.
  def self.trend_dates(first_day, last_day)
    dates = [first_day - 1]
    if (last_day - first_day).to_i > 120
      day = first_day.end_of_month
      while day < last_day
        dates << day
        day = (day + 1).end_of_month
      end
    else
      day = first_day + (7 - first_day.cwday)
      while day < last_day
        dates << day
        day += 7
      end
    end
    (dates + [last_day]).uniq
  end

  def self.trend_point(sets, day)
    expected = trend_rows(sets, 'expected', day)
    completed = trend_rows(sets, 'completed', day)
    with_other = completed + trend_other_done(sets, day)
    { date: day, expected_count: expected.size, completed_count: completed.size,
      expected_weight: TicketJourneyPerformance.weight(expected), completed_weight: TicketJourneyPerformance.weight(completed),
      completed_with_other_count: with_other.size, completed_with_other_weight: TicketJourneyPerformance.weight(with_other) }
  end

  def self.trend_other_done(sets, day)
    sets.fetch('other').select { |row| row[:delivered_at] <= day }
  end

  def self.trend_rows(sets, kind, day)
    return trend_rows(sets, 'completed', day) + trend_other_done(sets, day) if kind == 'completed_with_other'

    sets.fetch(kind).select do |row|
      expected_by_day = row[:expected_on] <= day || (row[:category] == 'beginning' && row[:expected_on] == day + 1)
      expected_by_day && (kind == 'expected' || row[:delivered_at] <= day)
    end
  end
end
