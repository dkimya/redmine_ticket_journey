# Live Time: current schedule/owner, historical status and owner To Do history.
class TicketJourneyPerformanceTime
  COLORS = %w[#00bc87 #008fff #ffad29 #f65362].freeze
  BUCKETS = ['0–15 days', '16–30 days', '31–60 days', '>60 days'].freeze
  LABELS = {
    'time_open' => 'All Open Tickets — Time', 'time_priority' => 'Priority Open Tickets',
    'time_immediate' => 'Immediate / Hot Fix Open Tickets', 'time_age_excluded' => 'Open Tickets Without Usable Owner To Do History',
    'time_priority_age_excluded' => 'Priority Open Tickets Without Usable Owner To Do History',
    'time_ongoing' => 'Ongoing Open Tickets — Excluded from Aging',
    'time_priority_ongoing' => 'Priority Ongoing Tickets — Excluded from Aging',
    'time_unfinished_at_deadline' => 'Unfinished at Deadline',
    'time_overdue' => 'Overdue Active Tickets', 'time_due_today' => 'Active Tickets Due Today',
    'time_missing_due' => 'Active Tickets Without Due Dates',
    'time_future_start' => 'Active Tickets With a Future Start Date',
    'time_sv' => 'Ticket Effort Variance Contributors', 'time_sv_excluded' => 'Effort Variance Data Review',
    'time_estimate_excluded' => 'Active Tickets Without Usable PM Estimates',
    'time_balance' => 'Estimate Balance Contributors',
    'time_active' => 'Active Open Tickets — Time',
    'time_archived' => 'Archived Tickets — Time',
    'time_delivered' => 'Monthly Productivity Contributors',
    'time_delivered_excluded' => 'Monthly Productivity Data Review'
  }.merge((0..3).to_h { |index| ["time_age_#{index}", BUCKETS[index]] })
   .merge((0..3).to_h { |index| ["time_priority_#{index}", "Priority: #{BUCKETS[index]}"] }).freeze

  def self.positive(value)
    TicketJourney::WorkingCalendar.positive_number(value)
  end

  # One batch-bounded query of visible direct entries. Work date, not record
  # creation date, is authoritative. Entries after as_of and negatives are omitted.
  def self.hours_for(ids, date, by_activity: false)
    result = Hash.new { |hash, id| hash[id] = [] }
    scope = TimeEntry.visible(User.current).where(issue_id: ids)
      .where('time_entries.spent_on <= ? AND time_entries.hours >= 0 AND time_entries.hours <= ?', date, Float::MAX)
      .group(:issue_id, :spent_on)
    scope = scope.group(:activity_id) if by_activity
    totals = scope.sum(:hours)
    activities = by_activity ? TimeEntryActivity.where(id: totals.keys.map(&:last).uniq).pluck(:id, :name).to_h : {}
    totals.each do |(id, day, activity_id), hours|
        number = hours.to_f
      next unless number.finite?

      entry = [day.to_date, number]
      entry.concat([activities[activity_id], activity_id]) if by_activity
      result[id] << entry
      end
    result
  end

  def self.spent(entries, date)
    entries.sum { |day, hours| day <= date ? hours : 0.0 }
  end

  # Bounded to the current issue batch; booked user, never entry creator.
  def self.owner_hours_for(ids, owner_ids, date, by_day: false)
    scope = TimeEntry.visible(User.current).where(issue_id: ids, user_id: owner_ids)
      .where('time_entries.spent_on <= ? AND time_entries.hours >= 0 AND time_entries.hours <= ?', date, Float::MAX)
    return scope.group(:issue_id, :user_id).sum(:hours) unless by_day

    result = Hash.new { |hash, key| hash[key] = [] }
    scope.group(:issue_id, :user_id, :spent_on).sum(:hours).each do |(issue_id, user_id, day), hours|
      value = hours.to_f
      result[[issue_id, user_id]] << [day.to_date, value] if value.finite?
    end
    result
  end

  def self.owner_report(rows, share, as_of: nil, end_of_day: false)
    factor = share / 100.0
    calculate(rows.map do |row|
      estimate = row[:estimate] && row[:estimate] * factor
      estimate = nil if end_of_day && estimate == 0
      row.merge(spent: row[:owner_spent],
        estimate: estimate,
        planned: row[:planned] && row[:planned] * factor)
    end, as_of: as_of, end_of_day: end_of_day)
  end

  def self.enrich(row, issue, date, calendar, entries, can_view_time, daily_hours)
    start = issue.start_date
    estimate = positive(issue.estimated_hours)
    hours = can_view_time ? spent(entries, date) : nil
    if row[:open] && TicketJourneyPerformance.aging_eligible?(row[:status_name])
      age = TicketJourneyPeriodicTime.calendar_duration(row[:current_owner_todo_on], date)
    elsif row[:done]
      age = TicketJourneyPeriodicTime.calendar_duration(row[:owner_todo_on], row[:delivered_at])
    end
    fraction = calendar.elapsed_fraction(start, issue.due_date, date, daily_hours: daily_hours)
    reasons = []
    reasons << 'Set Start Date' unless start
    reasons << 'Start Date is after report date' if start && start > date
    reasons << 'Set Due Date' unless issue.due_date
    reasons << 'Due Date must be after Start Date' if start && issue.due_date && issue.due_date <= start
    reasons << 'Schedule contains no working days' if start && issue.due_date && issue.due_date > start && fraction.nil?
    reasons << 'Set a positive finite PM Estimate' unless estimate
    reasons << 'Logged time unavailable under current permissions' unless can_view_time
    row.merge(start_date: start, estimate: estimate, spent: hours, age: age,
      priority: issue.priority&.name.to_s,
      schedule_elapsed: fraction, planned: reasons.empty? ? estimate * fraction : nil, exclusions: reasons,
      early_hours: can_view_time && start ? entries.sum { |day, value| day < start && day <= date ? value : 0.0 } : nil)
  end

  def self.priority?(row)
    row[:priority].match?(/urgent|immediate/i)
  end

  def self.bucket(age)
    return if age.nil?
    age <= 15 ? 0 : (age <= 30 ? 1 : (age <= 60 ? 2 : 3))
  end

  def self.calculate(rows, as_of: nil, month: nil, end_of_day: false)
    open = rows.select { |row| row[:open] && !TicketJourneyPerformance::OPEN_EXCLUDED_STATUSES.include?(row[:status_name]) }
    priority = open.select { |row| priority?(row) }
    age_eligible = open.select { |row| TicketJourneyPerformance.aging_eligible?(row[:status_name]) }
    active = age_eligible
    cutoff = as_of && (end_of_day ? TicketJourneyPerformance.deadline_cutoff(as_of) : as_of - 1)
    overdue = cutoff ? active.select { |row| row[:due] && row[:due] <= cutoff } : []
    unfinished_cutoff = end_of_day ? cutoff : as_of
    variance_candidates = active - overdue
    archived = rows.select { |row| row[:status_name].to_s.strip == 'Archived' }
    spent_population = open + archived
    priority_age_eligible = priority.select { |row| TicketJourneyPerformance.aging_eligible?(row[:status_name]) }
    sets = {
      'time_open' => open, 'time_priority' => priority,
      'time_unfinished_at_deadline' => unfinished_cutoff ? open.select { |row| row[:due] && row[:due] <= unfinished_cutoff } : [],
      'time_overdue' => overdue,
      'time_due_today' => as_of && cutoff < as_of ? active.select { |row| row[:due] == as_of } : [],
      'time_missing_due' => active.reject { |row| row[:due] },
      'time_future_start' => as_of ? active.select { |row| row[:start_date] && row[:start_date] > as_of } : [],
      'time_active' => active, 'time_archived' => archived,
      # Hot Fix is the Immediate view, not an invented tracker/custom-field rule.
      'time_immediate' => open.select { |row| row[:priority].match?(/immediate/i) },
      'time_ongoing' => open - age_eligible,
      'time_priority_ongoing' => priority - priority_age_eligible,
      'time_age_excluded' => age_eligible.select { |row| row[:age].nil? },
      'time_priority_age_excluded' => priority_age_eligible.select { |row| row[:age].nil? },
      'time_sv' => variance_candidates.select { |row| row[:exclusions].empty? },
      'time_sv_excluded' => variance_candidates.reject { |row| row[:exclusions].empty? },
      'time_estimate_excluded' => active.reject { |row| row[:estimate] },
      'time_balance' => active.select { |row| row[:estimate] && !row[:spent].nil? }
    }
    monthly = month ? rows.select { |row| TicketJourneyPerformance.monthly_delivery?(row, month.beginning_of_month, month) } : []
    sets['time_delivered'] = monthly.select { |row| !row[:missing_weight] && !row[:spent].nil? }
    sets['time_delivered_excluded'] = monthly.reject { |row| !row[:missing_weight] && !row[:spent].nil? }
    if month
      missing_completion = rows.select { |row| TicketJourneyPerformance.delivery_eligible?(row) && row[:done] && !row[:delivered_at] }
      sets['time_delivered_excluded'] += missing_completion
    end
    4.times do |index|
      sets["time_age_#{index}"] = age_eligible.select { |row| bucket(row[:age]) == index }
      sets["time_priority_#{index}"] = priority_age_eligible.select { |row| bucket(row[:age]) == index }
    end
    sv = sets['time_sv']
    planned = sv.sum { |row| row[:planned] }
    actual = sv.sum { |row| row[:spent] }
    balance_rows = sets['time_balance']
    balance_estimate = balance_rows.sum { |row| row[:estimate] }
    balance_spent = balance_rows.sum { |row| row[:spent] }
    difference = balance_spent - balance_estimate unless balance_rows.empty?
    difference_percent = difference * 100 / balance_estimate if balance_estimate.positive?
    estimates = active.filter_map { |row| row[:estimate] }
    hours = spent_population.filter_map { |row| row[:spent] }
    open_hours = open.filter_map { |row| row[:spent] }
    spent_groups = { active_spent: active, ongoing_spent: open - active, archived_spent: archived }.transform_values do |group|
      values = group.filter_map { |row| row[:spent] }
      group.any? && values.empty? ? nil : values.sum
    end
    excluded_estimate_hours = sets['time_estimate_excluded'].filter_map { |row| row[:spent] }
    overdue_estimates = overdue.filter_map { |row| row[:estimate] }
    overdue_hours = overdue.filter_map { |row| row[:spent] }
    overdue_comparable = overdue.select { |row| row[:estimate] && !row[:spent].nil? }
    { sets: sets, open: open.size, priority: priority.size,
      estimate: estimates.empty? ? nil : estimates.sum, spent: hours.empty? ? nil : hours.sum,
      open_spent: open_hours.empty? ? nil : open_hours.sum,
      **spent_groups,
      overdue_percent: active.empty? ? nil : overdue.size * 100.0 / active.size,
      overdue_estimate: overdue.any? && overdue_estimates.empty? ? nil : overdue_estimates.sum,
      overdue_spent: overdue.any? && overdue_hours.empty? ? nil : overdue_hours.sum,
      overdue_difference: overdue_comparable.any? ? overdue_comparable.sum { |row| row[:spent] - row[:estimate] } : nil,
      overdue_comparable: overdue_comparable.size,
      time_unavailable: spent_population.count { |row| row[:spent].nil? },
      estimate_excluded_spent: excluded_estimate_hours.empty? ? nil : excluded_estimate_hours.sum,
      difference: difference, difference_percent: difference_percent,
      balance: difference && -difference, balance_percent: difference_percent && -difference_percent,
      balance_estimate: balance_estimate, balance_spent: balance_spent,
      planned: planned, actual: actual,
      sv: planned.positive? ? (planned - actual) * 100 / planned : nil,
      early_hours: open.sum { |row| row[:early_hours].to_f } }
  end

  def self.trend_points(date)
    TicketJourneyPerformance.completed_month_ends(date).map do |day|
      { date: day, count: 0, weight: 0.0, hours: 0.0, excluded: 0, missing_completion: 0 }
    end
  end

  def self.add_productivity!(point, row, hours, activity_hours: nil)
    return unless TicketJourneyPerformance.delivery_eligible?(row) && row[:done]
    unless row[:delivered_at]
      point[:missing_completion] += 1
      return
    end
    return unless TicketJourneyPerformance.monthly_delivery?(row, point[:date].beginning_of_month, point[:date])
    if row[:missing_weight] || hours.nil?
      point[:excluded] += 1
    else
      point[:count] += 1
      point[:weight] += row[:weight]
      point[:hours] += hours
      point[:activity_hours] = point.fetch(:activity_hours, 0.0) + activity_hours unless activity_hours.nil?
    end
  end

  def self.finish_trend!(points)
    points.each { |point| point[:productivity] = point[:hours].positive? ? point[:weight] / point[:hours] : nil }
  end

  def self.activity_productivity(points)
    points.map do |point|
      hours = point.fetch(:activity_hours, point[:hours])
      point.merge(hours: hours, productivity: hours.positive? ? point[:weight] / hours : nil)
    end
  end
end
