# Periodic Time: ticket attribution is current owner; personal time
# always follows TimeEntry.user_id. All loaders are read-only and batch bounded.
class TicketJourneyPeriodicTime
  WORK_CATEGORIES = %w[expected_done expected_unfinished other archived ongoing excluded unclassified].freeze
  GROUP_FIELDS = { 'actor' => :report_owner_name, 'project' => :project_name,
    'tracker' => :tracker_name, 'status' => :status_name }.freeze

  def self.group_value(row, key)
    GROUP_FIELDS.key?(key) ? row[GROUP_FIELDS[key]].to_s : ''
  end

  METRICS = {
    'owner_dtc' => ['Last Owner DTC', 'days', :plan_minus_actual],
    'dtc' => ['Ticket Total DTC', 'days', :plan_minus_actual],
    'priority_dtc' => ['Priority Ticket Total DTC', 'days', :plan_minus_actual],
    'ticket_cost' => ['Ticket Cost (Est. vs Actual)', 'h', :plan_minus_actual],
    'expected_done_hours' => ['Owner Hours on Completed Expected Tickets', 'h', :plan_minus_actual],
    'other_hours' => ['Owner Logged Time — Other Tickets', 'h', :plan_minus_actual],
    'total_hours' => ['Owner Hours Logged in the Report Period', 'h', :actual_minus_plan],
    'daily_hours' => ['Average Logged Time per Owner-Workday', 'h/day', :actual_minus_plan],
    'efficiency' => ['Delivered Expected Complexity Weight / Owner Hour', 'CW/h', :actual_minus_plan]
  }.freeze
  LABELS = METRICS.transform_values(&:first).merge(
    'expected_done_all' => 'All Owner Hours on Completed Expected Work',
    'expected_work_hours' => 'Logged Hours on the Full Expectation Package',
    'expected_unfinished' => 'Owner Hours on Unfinished Expected Work',
    'unclassified' => 'Owner Hours with Unavailable Ticket Owner',
    'archived_hours' => 'Logged Hours on Currently Archived Tickets',
    'ongoing_hours' => 'Logged Hours on Current Ongoing Tickets',
    'excluded_hours' => 'Logged Hours on Current On-Hold Tickets',
    'time_mix' => 'Logged Time by Activity and User',
    'ownership_review' => 'Logged Time on Tickets with Recorded Owner Changes',
    'reassigned' => 'Reassigned Tickets',
    'owner_dtc_excluded' => 'Completed Tickets Without Usable Owner To-Do History',
    'cost_excluded' => 'Done Tickets Excluded from Cost Comparison',
    'expected_done_excluded' => 'Completed Expected Tickets Excluded from Owner-Hours Comparison',
    'efficiency_excluded' => 'Expected Tickets Excluded from Efficiency Comparison',
    'dtc_excluded' => 'Completed Tickets Without Usable First To Do History'
  ).freeze

  def self.load_hours(ids, first_day, last_day, owners, owner_only: false)
    visible = TimeEntry.visible(User.current).where(issue_id: ids).where('time_entries.spent_on <= ?', last_day)
    period = visible.where(spent_on: first_day..last_day)
    logs = Hash.new { |hash, id| hash[id] = Hash.new { |by_user, user| by_user[user] = [] } }
    invalid_logs = {}
    grouped_hours(period.where(user_id: owners), :issue_id, :user_id, :spent_on).each do |id, user, day, hours, invalid|
      invalid = invalid.to_i
      logs[id][user.to_s] << [day.to_date, finite_sum(hours)] unless hours.nil?
      invalid_logs[[id, user, day]] = invalid if invalid.positive?
    end
    return { costs: {}, invalid_costs: {}, logs: logs, invalid_logs: invalid_logs } if owner_only

    costs, invalid_costs = {}, {}
    grouped_hours(visible, :issue_id).each do |id, hours, invalid|
      invalid = invalid.to_i
      costs[id] = finite_sum(hours) unless hours.nil?
      invalid_costs[id] = invalid if invalid.positive?
    end
    mix = Hash.new { |hash, id| hash[id] = [] }
    grouped_hours(period, :issue_id, :user_id, :activity_id, :spent_on).each do |id, user, activity, day, hours, invalid|
      invalid = invalid.to_i
      entry = { user_id: user.to_s, activity_id: activity.to_s, day: day.to_date }
      mix[id] << entry.merge(hours: finite_sum(hours)) unless hours.nil?
      mix[id] << entry.merge(hours: nil, invalid_count: invalid) if invalid.positive?
    end
    { costs: costs, invalid_costs: invalid_costs, logs: logs, invalid_logs: invalid_logs, mix: mix }
  end

  def self.grouped_hours(scope, *columns)
    # A NULL sum means the group has no valid entries. Zero is valid logged time.
    valid_hours = Arel.sql('SUM(CASE WHEN time_entries.hours >= 0 AND time_entries.hours <= ? THEN time_entries.hours END)', Float::MAX)
    invalid_count = Arel.sql('COUNT(CASE WHEN time_entries.hours < 0 OR time_entries.hours > ? OR time_entries.hours IS NULL THEN 1 END)', Float::MAX)
    scope.group(*columns).pluck(*columns, valid_hours, invalid_count)
  end
  private_class_method :grouped_hours

  def self.efficiency_month_ends(report_end)
    TicketJourneyPerformance.completed_month_ends(report_end + 1)
  end

  def self.efficiency_pair?(row, hours)
    !row[:missing_weight] && row[:estimate] && !hours.nil?
  end

  def self.efficiency_rate(weight, hours)
    weight.to_f / hours if hours&.positive?
  end

  def self.efficiency_planned_hours(estimated_hours, owner_share)
    finite_sum(estimated_hours * owner_share / 100.0) unless owner_share.nil?
  end

  # An empty set is evidence of no entries only for a viewer who can see all
  # time entries in the ticket's project. Missing keys mean unverified coverage.
  def self.verified_logged_owners(issues, history, report_end)
    user = User.current
    candidates = issues.select do |issue|
      history.fetch(issue.id, []).any? do |journal|
        journal.created_on.in_time_zone.to_date <= report_end && journal.details.any? do |detail|
          owner_change?(detail) && detail.old_value.present? && detail.value.present?
        end
      end
    end
    permissions = candidates.map(&:project).uniq(&:id).to_h do |project|
      full_visibility = user.allowed_to?(:view_time_entries, project) &&
        (user.admin? || user.roles_for_project(project).any? do |role|
          role.allowed_to?(:view_time_entries) && role.time_entries_visibility == 'all'
        end)
      [project.id, full_visibility]
    end
    owners = candidates.select { |issue| permissions[issue.project_id] }.to_h { |issue| [issue.id, Set.new] }
    return owners if owners.empty?

    TimeEntry.visible(user).where(issue_id: owners.keys).where('time_entries.spent_on <= ?', report_end)
      .distinct.pluck(:issue_id, :user_id).each { |issue_id, user_id| owners.fetch(issue_id).add(user_id.to_s) }
    owners
  end

  def self.completion_history(row, history, statuses, report_end, logged_owner_ids: nil)
    ordered = history.sort_by { |journal| [journal.created_on, journal.id] }
    first_change = ordered.lazy.flat_map(&:details).find { |detail| owner_change?(detail) }
    owner = first_change ? first_change.old_value.to_s : row[:owner_id]
    first_status_change = ordered.lazy.flat_map(&:details).find do |detail|
      detail.property == 'attr' && detail.prop_key == 'status_id' && detail.old_value.to_s != detail.value.to_s
    end
    status = first_status_change ? statuses[first_status_change.old_value.to_s]&.name.to_s.strip : row[:status_name]
    first_ticket_todo = first_owner_todo = ticket_todo_at_completion = owner_todo_at_completion = nil
    reassigned_todo = nil
    owner_todo_inferred = false
    reassignments = []

    ordered.each do |journal|
      day = journal.created_on.in_time_zone.to_date
      break if day > report_end

      changes = journal.details.select { |detail| owner_change?(detail) }
      changes.each do |detail|
        owner = detail.value.to_s
        first_owner_todo = nil
        reassigned_todo = nil
        if detail.old_value.present?
          reassignments << { day: day, journal_id: journal.id, old_id: detail.old_value.to_s, new_id: owner }
          if owner.present? && status == 'To-Do' && logged_owner_ids && !logged_owner_ids.include?(detail.old_value.to_s)
            reassigned_todo = day
          end
        end
      end
      journal.details.each do |detail|
        next if detail.old_value.to_s == detail.value.to_s || detail.property != 'attr'

        if detail.prop_key == 'status_id'
          status = statuses[detail.value.to_s]&.name.to_s.strip
          if status == 'To-Do'
            first_ticket_todo ||= day
            first_owner_todo ||= day
          end
          if status == 'Done / Closed' && statuses[detail.old_value.to_s]&.name.to_s.strip != status && day == row[:delivered_at]
            ticket_todo_at_completion = first_ticket_todo
            owner_todo_at_completion = owner == row[:owner_id] ? (first_owner_todo || reassigned_todo) : nil
            owner_todo_inferred = owner_todo_at_completion.present? && first_owner_todo.nil?
          end
        end
      end
    end
    current_owner_todo = (first_owner_todo || reassigned_todo) if owner.present? && owner == row[:owner_id]
    { ticket_todo_on: ticket_todo_at_completion, owner_todo_on: owner_todo_at_completion,
      owner_todo_inferred: owner_todo_inferred, current_owner_todo_on: current_owner_todo,
      current_owner_todo_inferred: current_owner_todo.present? && first_owner_todo.nil?,
      reassignments: reassignments }
  end

  def self.owner_change?(detail)
    detail.property == 'cf' && detail.prop_key == '57' && detail.old_value.to_s != detail.value.to_s
  end

  def self.calendar_duration(first, last)
    (last - first).to_i if first && last && last >= first
  end

  def self.finite_sum(value)
    number = value.to_f
    number if number.finite? && number >= 0
  end

  def self.enrich(row, issue, hours, time_allowed, owner_visible)
    cost = time_allowed ? hours[:costs].fetch(issue.id, 0.0) : nil
    cost = nil if hours[:invalid_costs].fetch(issue.id, 0).positive?
    logs = hours[:logs].fetch(issue.id, {})
    invalid_users = hours[:invalid_logs].select { |(id, _user, _day), _count| id == issue.id }.to_h
    row.merge(created_date: issue.created_on.in_time_zone.to_date,
      estimate: TicketJourney::WorkingCalendar.positive_number(issue.estimated_hours),
      priority: issue.priority&.name.to_s, ticket_hours: cost, time_allowed: time_allowed,
      owner_visible: owner_visible, owner_logs: time_allowed ? logs : {}, invalid_logs: invalid_users,
      mix_records: time_allowed ? hours.fetch(:mix, {}).fetch(issue.id, []) : [],
      invalid_costs: hours[:invalid_costs].fetch(issue.id, 0))
  end

  def self.personal_hours(row, owner_id, first_day, last_day)
    return nil unless row[:time_allowed]
    return nil if invalid_count(row, owner_id, first_day, last_day).positive?
    entries = row.fetch(:owner_logs, {}).fetch(owner_id, []).select { |day, _hours| day.between?(first_day, last_day) }
    return nil if entries.any? { |_day, hours| hours.nil? }
    finite_sum(entries.sum { |_day, hours| hours })
  end

  def self.invalid_count(row, owner_id, first_day, last_day)
    row.fetch(:invalid_logs, {}).sum do |(id, user, day), count|
      id == row[:id] && user.to_s == owner_id && day.to_date.between?(first_day, last_day) ? count : 0
    end
  end

  def self.metric(plan, actual, direction, rows, **extra)
    plan = finite_sum(plan) unless plan.nil?
    actual = finite_sum(actual) unless actual.nil?
    delta = plan.nil? || actual.nil? ? nil : TicketJourneyPeriodicTickets.deviation(plan, actual, direction)
    { plan: plan, actual: actual, deviation: delta, rows: rows }.merge(extra)
  end

  def self.mean(values)
    values.empty? ? nil : values.sum.to_f / values.size
  end

  def self.work_category(row, expected_ids, completed_ids)
    return 'archived' if TicketJourneyPeriodicTickets.current_status(row) == 'Archived'
    return 'ongoing' if TicketJourneyPeriodicTickets.current_status(row) == 'Ongoing'
    return 'excluded' if TicketJourneyPeriodicTickets.excluded?(row)
    return 'unclassified' unless row[:owner_visible]
    return 'expected_done' if completed_ids.include?(row[:id])
    expected_ids.include?(row[:id]) ? 'expected_unfinished' : 'other'
  end

  def self.reconciliation(breakdown)
    parts = %w[expected_done expected_unfinished].map { |key| breakdown[key] }
    breakdown.except('expected_done', 'expected_unfinished').merge(
      'expected_work' => parts.any?(&:nil?) ? nil : finite_sum(parts.sum))
  end

  def self.owner_report(rows, owner_id, first_day, last_day, calendar, settings, daily_hours,
    total_available:, any_time_available: true, package: nil, completion_range: nil, comparison_range: nil)
    comparison_first, comparison_last = comparison_range || [first_day, last_day]
    own = rows.select { |row| row[:owner_visible] && row[:owner_id] == owner_id }
    tickets = package || TicketJourneyPeriodicTickets.calculate(own, first_day, last_day, with_trends: false)
    done = tickets[:sets]['actual']
    done = done.select { |row| row[:delivered_at].between?(*completion_range) } if completion_range
    expected = tickets[:sets]['expected']
    expected_ids = expected.map { |row| row[:id] }.to_set
    completed_ids = tickets[:sets]['completed'].map { |row| row[:id] }.to_set
    # Personal time belongs to the logged user, not the entry creator or ticket owner.
    personal = rows.filter_map do |row|
      entries = row.fetch(:owner_logs, {}).fetch(owner_id, []).select { |day, _hours| day.between?(first_day, last_day) }
      next if entries.empty? && invalid_count(row, owner_id, first_day, last_day).zero?
      category = work_category(row, expected_ids, completed_ids)
      row.merge(log_owner_id: owner_id, personal_hours: personal_hours(row, owner_id, first_day, last_day), time_category: category)
    end
    logs = personal.group_by { |row| row[:time_category] }
    sum_logs = lambda do |items|
      items.any? { |row| row[:personal_hours].nil? } ? nil : finite_sum(items.sum { |row| row[:personal_hours] })
    end
    days = calendar.days(first_day, last_day)
    capacity = days.positive? ? days * daily_hours : nil
    share = TicketJourney::PerformanceSettings.periodic_target(settings, 'performance_periodic_owner_share')
    cost_rows = done.select { |row| row[:estimate] && !row[:ticket_hours].nil? }
    cost_plan = cost_rows.sum { |row| row[:estimate] }
    cost_actual = cost_rows.sum { |row| row[:ticket_hours] }
    cost_plan = cost_actual = nil if done.any? && cost_rows.empty?
    expected_done = tickets[:sets]['completed'].select { |row| row[:estimate] && !personal_hours(row, owner_id, comparison_first, comparison_last).nil? }
    expected_done = expected_done.map { |row| row.merge(comparison_owner_hours: personal_hours(row, owner_id, first_day, last_day)) }
    expected_plan = share.nil? ? nil : expected_done.sum { |row| row[:estimate] } * share / 100.0
    expected_actual = expected_done.sum { |row| personal_hours(row, owner_id, first_day, last_day) }
    expected_plan = expected_actual = nil if tickets[:sets]['completed'].any? && expected_done.empty?
    dtc_rows = done.select { |row| calendar_duration(row[:ticket_todo_on], row[:delivered_at]) }
    priority_rows = dtc_rows.select { |row| TicketJourneyPerformanceTime.priority?(row) }
    owner_dtc_rows = done.select { |row| calendar_duration(row[:owner_todo_on], row[:delivered_at]) }
    efficiency_rows = expected.select do |row|
      efficiency_pair?(row, personal_hours(row, owner_id, comparison_first, comparison_last))
    end
    expected_weight = TicketJourneyPerformance.weight(efficiency_rows)
    delivered_weight = TicketJourneyPerformance.weight(efficiency_rows.select do |row|
      completed_ids.include?(row[:id]) && (!completion_range || row[:delivered_at].between?(*completion_range))
    end)
    planned_effort = efficiency_planned_hours(efficiency_rows.sum { |row| row[:estimate] }, share)
    actual_effort = finite_sum(efficiency_rows.sum { |row| personal_hours(row, owner_id, first_day, last_day) })
    cw_plan = efficiency_rate(expected_weight, planned_effort)
    cw_actual = efficiency_rate(delivered_weight, actual_effort)
    total_actual = total_available ? sum_logs.call(personal) : nil
    other_rows = logs.fetch('other', [])
    other_actual = total_available ? sum_logs.call(other_rows) : nil
    extra_work = expected.any? && tickets[:sets]['debt'].empty? && completed_ids.size == expected_ids.size
    result = {
      'owner_dtc' => metric(TicketJourney::PerformanceSettings.periodic_target(settings, 'performance_periodic_last_owner_dtc_target'), mean(owner_dtc_rows.map { |row| calendar_duration(row[:owner_todo_on], row[:delivered_at]) }), :plan_minus_actual, owner_dtc_rows),
      'dtc' => metric(TicketJourney::PerformanceSettings.periodic_target(settings, 'performance_periodic_dtc_target'), mean(dtc_rows.map { |row| calendar_duration(row[:ticket_todo_on], row[:delivered_at]) }), :plan_minus_actual, dtc_rows),
      'priority_dtc' => metric(TicketJourney::PerformanceSettings.periodic_target(settings, 'performance_periodic_priority_dtc_target'), mean(priority_rows.map { |row| calendar_duration(row[:ticket_todo_on], row[:delivered_at]) }), :plan_minus_actual, priority_rows),
      'ticket_cost' => metric(cost_plan, cost_actual, :plan_minus_actual, cost_rows),
      'expected_done_hours' => metric(expected_plan, expected_actual, :plan_minus_actual, expected_done),
      'other_hours' => metric(0, other_actual, :plan_minus_actual, other_rows,
        extra_hours: extra_work ? other_actual : 0.0, unplanned_hours: extra_work ? 0.0 : other_actual),
      'total_hours' => metric(capacity, total_actual, :actual_minus_plan, personal),
      'daily_hours' => metric(days.positive? ? daily_hours : nil, total_actual && days.positive? ? total_actual.to_f / days : nil, :actual_minus_plan, personal),
      'efficiency' => metric(cw_plan, cw_actual, :actual_minus_plan, efficiency_rows,
        expected_weight: expected_weight, delivered_weight: delivered_weight, planned_effort: planned_effort, actual_effort: actual_effort)
    }
    sets = result.transform_values { |entry| entry[:rows] }.merge(
      'expected_done_all' => logs.fetch('expected_done', []),
      'expected_work_hours' => logs.fetch('expected_done', []) + logs.fetch('expected_unfinished', []),
      'expected_unfinished' => logs.fetch('expected_unfinished', []), 'unclassified' => logs.fetch('unclassified', []),
      'archived_hours' => logs.fetch('archived', []), 'excluded_hours' => logs.fetch('excluded', []),
      'ongoing_hours' => logs.fetch('ongoing', []),
      'time_mix' => personal,
      'ownership_review' => personal.select { |row| Array(row[:extraordinary_reasons]).include?('Ticket Owner changed') },
      'reassigned' => own.select do |row|
        Array(row[:reassignments]).any? do |change|
          change[:day].between?(first_day, last_day) ||
            (TicketJourneyPeriodicTickets.delivered?(row, first_day, last_day) && change[:day] <= row[:delivered_at])
        end
      end,
      'owner_dtc_excluded' => done - owner_dtc_rows,
      'cost_excluded' => done - cost_rows, 'efficiency_excluded' => expected - efficiency_rows,
      'expected_done_excluded' => tickets[:sets]['completed'].reject { |row| expected_done.any? { |item| item[:id] == row[:id] } },
      'dtc_excluded' => done - dtc_rows)
    breakdown = WORK_CATEGORIES.to_h { |key| [key, any_time_available ? sum_logs.call(logs.fetch(key, [])) : nil] }
    { metrics: result, sets: sets, tickets: tickets, personal: personal,
      breakdown: breakdown, reconciliation: reconciliation(breakdown),
      days: days, capacity: capacity,
      done_count: done.size, expected_done_count: tickets[:sets]['completed'].size,
      valid_visible_hours: any_time_available ? sum_logs.call(personal) : nil,
      expected_done_raw_hours: any_time_available ? sum_logs.call(logs.fetch('expected_done', [])) : nil,
      all_done_visible_cost: done.any? { |row| row[:ticket_hours].nil? } ? nil : finite_sum(done.sum { |row| row[:ticket_hours] }),
      invalid_rows: personal.count { |row| row[:personal_hours].nil? }, available: total_available }
  end

  def self.aggregate(reports, settings)
    metrics = METRICS.keys.to_h do |key|
      values = reports.map { |report| report[:metrics][key] }
      sum = ->(field) { values.any? { |value| value[field].nil? } ? nil : finite_sum(values.sum { |value| value[field] }) }
      plan, actual = sum.call(:plan), sum.call(:actual)
      if %w[owner_dtc dtc priority_dtc].include?(key)
        plan = values.first&.fetch(:plan)
        start_field = key == 'owner_dtc' ? :owner_todo_on : :ticket_todo_on
        actual = mean(values.flat_map { |value| value[:rows].map { |row| calendar_duration(row[start_field], row[:delivered_at]) } })
      elsif key == 'ticket_cost'
        pairs = values.flat_map { |value| value[:rows] }
        plan = pairs.sum { |row| row[:estimate] }
        actual = pairs.sum { |row| row[:ticket_hours] }
        plan = actual = nil if pairs.empty? && reports.sum { |report| report[:done_count] }.positive?
      elsif key == 'expected_done_hours'
        pairs = values.flat_map { |value| value[:rows] }
        share = TicketJourney::PerformanceSettings.periodic_target(settings, 'performance_periodic_owner_share')
        plan = share.nil? ? nil : pairs.sum { |row| row[:estimate] } * share / 100.0
        actual = pairs.sum { |row| row[:comparison_owner_hours] }
        plan = actual = nil if pairs.empty? && reports.sum { |report| report[:expected_done_count] }.positive?
      elsif key == 'daily_hours'
        days = reports.sum { |report| report[:days] }
        capacity = reports.any? { |report| report[:capacity].nil? } ? nil : reports.sum { |report| report[:capacity] }
        hours = reports.map { |report| report[:metrics]['total_hours'][:actual] }
        plan = days.positive? && capacity ? capacity.to_f / days : nil
        actual = days.positive? && hours.none?(&:nil?) ? hours.sum.to_f / days : nil
      elsif key == 'efficiency'
        effort = sum.call(:planned_effort)
        actual_effort = sum.call(:actual_effort)
        plan = efficiency_rate(sum.call(:expected_weight), effort)
        actual = efficiency_rate(sum.call(:delivered_weight), actual_effort)
      end
      entry = metric(plan, actual, METRICS[key][2], values.flat_map { |value| value[:rows] })
      if key == 'efficiency'
        %i[expected_weight delivered_weight planned_effort actual_effort].each { |field| entry[field] = sum.call(field) }
      end
      if key == 'other_hours'
        entry[:extra_hours] = sum.call(:extra_hours)
        entry[:unplanned_hours] = sum.call(:unplanned_hours)
      end
      [key, entry]
    end
    breakdown = WORK_CATEGORIES.to_h do |key|
      values = reports.map { |report| report[:breakdown][key] }
      [key, values.any?(&:nil?) ? nil : values.sum]
    end
    { metrics: metrics, sets: LABELS.keys.to_h { |key| [key, reports.flat_map { |report| report[:sets].fetch(key) }] },
      breakdown: breakdown, reconciliation: reconciliation(breakdown),
      valid_visible_hours: reports.any? { |report| report[:valid_visible_hours].nil? } ? nil : reports.sum { |report| report[:valid_visible_hours] },
      expected_done_raw_hours: reports.any? { |report| report[:expected_done_raw_hours].nil? } ? nil : reports.sum { |report| report[:expected_done_raw_hours] },
      all_done_visible_cost: reports.any? { |report| report[:all_done_visible_cost].nil? } ? nil : reports.sum { |report| report[:all_done_visible_cost] },
      invalid_rows: reports.sum { |report| report[:invalid_rows] }, available: reports.all? { |report| report[:available] } }
  end
end
