class TicketJourneyQaReport
  TASK_TRACKER = 'Task (Business Jobs)'.freeze
  EMPTY_TASK_TIME = { days: 0.0, measured: 0, hours: 0.0, visible: 0, unavailable: 0 }.freeze
  TECHNICAL_TRACKERS = ['Bug', 'Change Request / Improvement', 'Feature'].freeze
  GATES = ['Feedback', 'Final Check'].freeze
  GATE_ROLES = { 'Feedback' => 'QA', 'Final Check' => 'QA-L2' }.freeze
  FALSE_PASS_SOURCES = ['Review', 'Ready to Merge', 'Final Check'].freeze
  COMPLETED = ['Done / Closed', 'Done', 'Closed'].freeze
  REJECTED_BUGS = %w[Rejected Duplicate].freeze
  FALSE_PASS_REASON = 'False QA Pass'.freeze
  BUG_CREDIT_WEIGHT = 1
  FALSE_PASS_WEIGHT = -1
  TEST_ESCAPE_WEIGHT = -2
  TEST_ACTIVITY = 'Test / QA / Feedback'.freeze
  DETECTED_BY = 'Detected By'.freeze

  def self.changes(history, statuses)
    history.flat_map do |journal|
      reason = TicketJourneyReturnReasonAssignment.recorded_reason(journal)
      journal.details.filter_map do |detail|
        next unless detail.property == 'attr' && detail.prop_key == 'status_id'

        assignments = statuses[detail.value.to_s]&.name&.strip == 'Returned' ? TicketJourneyReturnReasonAssignment.assignments_for(journal, detail) : []
        assignment = assignments.last
        { id: detail.id, journal_id: journal.id, at: journal.created_on, user_id: journal.user_id,
          from: statuses[detail.old_value.to_s]&.name&.strip, to: statuses[detail.value.to_s]&.name&.strip,
          reason: reason || assignment&.return_reason, recorded_reason: reason, reason_assignment: assignment,
          reason_assignment_history: assignments }
      end
    end
  end

  def self.false_passes(changes, reason_visible:, include_resolved: false)
    pass = nil
    last_reason = nil
    changes.filter_map do |change|
      if change[:from] == 'Feedback' && change[:to] == 'Review'
        pass = change
        next
      end
      pass = nil if change[:to] == 'Feedback' || COMPLETED.include?(change[:to])
      next unless change[:to] == 'Returned'

      reason = reason_visible ? change[:reason] : nil
      prior_reason = reason ? nil : last_reason
      last_reason = change if reason
      previous_pass, pass = pass, nil
      next unless previous_pass && FALSE_PASS_SOURCES.include?(change[:from])

      next if reason && reason != FALSE_PASS_REASON && !(include_resolved && change[:reason_assignment])

      change.merge(reason: reason, pass: previous_pass, prior_reason: prior_reason)
    end
  end

  def self.status_at(issue, changes, cutoff, statuses)
    later = changes.find { |change| change[:at] > cutoff }
    later ? later[:from] : statuses[issue.status_id.to_s]&.name&.strip
  end

  def self.test_time(entries, first_return_at)
    return_day = first_return_at&.in_time_zone&.to_date
    entries.each_with_object({ work: 0.0, rework: 0.0 }) do |(day, hours, activity), totals|
      next unless activity == TEST_ACTIVITY

      totals[return_day && day > return_day ? :rework : :work] += hours
    end
  end

  # An observed entry is required for elapsed time. A verdict can still count
  # when the ticket's history has no corresponding entry into the gate.
  def self.gate_history(changes)
    entered = {}
    verdicts = changes.filter_map do |change|
      from, to, at = change.values_at(:from, :to, :at)
      next if from == to

      started = entered.delete(from)
      entered[to] = at if GATES.include?(to)
      passed = (from == 'Feedback' && to == 'Review') || (from == 'Final Check' && COMPLETED.include?(to))
      next unless GATES.include?(from) && (passed || to == 'Returned')

      { role: GATE_ROLES.fetch(from), actor: change[:user_id], outcome: passed ? :passed : :returned,
        days: calendar_days(started, at) }
    end
    [verdicts, entered]
  end

  def self.calendar_days(started, finish)
    (finish - started) / 86400.0 if started && finish >= started
  end

  attr_reader :queue, :bugs, :returns, :return_reasons, :passes, :tested,
              :time, :time_unavailable, :activity_configured, :detected_field, :dashboard_rows

  def initialize(project_ids:, user:, finish:, start: nil, tester_ids: [], tester_roles: nil, include_tasks: false,
                 listed_tester_ids: tester_ids, issue_ids: nil)
    @user, @start, @finish = user, start, finish
    @tester_ids = tester_ids.to_set
    @tester_roles = tester_roles
    @listed_tester_ids = listed_tester_ids.to_set
    @cutoff = finish.in_time_zone.end_of_day
    @statuses = IssueStatus.all.index_by { |status| status.id.to_s }
    fields = IssueCustomField.where(name: DETECTED_BY).limit(2).to_a
    @detected_field = fields.first if fields.one?
    trackers = include_tasks ? TECHNICAL_TRACKERS + [TASK_TRACKER] : TECHNICAL_TRACKERS
    @issues = Issue.visible(user).where(project_id: project_ids)
      .joins(:tracker).where(trackers: { name: trackers })
    @issues = @issues.where(id: issue_ids) if issue_ids
    @queue, @bugs, @returns, @passes = [], [], [], []
    @return_reasons = Hash.new(0)
    @tested = []
    @dashboard_rows = []
    @time = { work: 0.0, rework: 0.0 }
    @tester_time = Hash.new { |hash, id| hash[id] = { work: 0.0, rework: 0.0 } }
    @time_unavailable = 0
    @task_time_by_assignee = Hash.new { |groups, key| groups[key] = EMPTY_TASK_TIME.dup }
    @activity_ids = TimeEntryActivity.where(name: TEST_ACTIVITY).pluck(:id, :name).filter_map do |id, name|
      id if name == TEST_ACTIVITY
    end
    @activity_configured = @activity_ids.any?
  end

  def calculate
    Issue.uncached do
      columns = Issue.column_names.reject { |name| name == 'description' }.map { |name| "issues.#{name}" }
      @issues.where('issues.created_on <= ?', @cutoff).select(columns).preload(:project, :tracker)
        .find_in_batches(batch_size: TicketJourneyPerformance::BATCH_SIZE) do |batch|
          tasks, technical = batch.partition { |issue| issue.tracker.name == TASK_TRACKER }
          scan(technical) if technical.any?
          scan_task_feedback(tasks) if tasks.any?
      end
      assign_queue_at_cutoff
    end
    self
  end

  def task_feedback
    totals = @task_time_by_assignee.values.each_with_object(EMPTY_TASK_TIME.dup) do |group, sum|
      sum.merge!(group) { |_key, total, value| total + value }
    end
    task_feedback_stats(totals)
  end

  def task_feedback_by_assignee
    %i[testers other unassigned].each_with_object({}) do |group, summary|
      next if group == :unassigned && !@task_time_by_assignee.key?(group)

      summary[group] = task_feedback_stats(@task_time_by_assignee.fetch(group, EMPTY_TASK_TIME))
    end
  end

  def self.feedback_days(changes, status, cutoff)
    entered = nil
    days = nil
    changes.each do |change|
      from, to, at = change.values_at(:from, :to, :at)
      next if from == to

      if to == 'Feedback'
        entered = at
        days = nil
      elsif from == 'Feedback'
        days = calendar_days(entered, at)
        entered = nil
      end
    end
    status == 'Feedback' ? calendar_days(entered, cutoff) : days
  end

  def self.correction_history(ids)
    TicketJourneyQaCorrection.where(issue_id: ids).order(:id).group_by { |record| [record.issue_id, record.journal_detail_id] }
  end

  def tester_results(ids)
    results = ids.index_with do |id|
      @tester_time.fetch(id, { work: 0.0, rework: 0.0 }).merge(passed: 0, caught: 0,
        false_passes: 0, escapes: 0, points: 0)
    end
    @passes.each do |row|
      row[:actors].each { |id| results[id][:passed] += 1 if results.key?(id) }
    end
    @bugs.each do |row|
      next if REJECTED_BUGS.include?(row[:status])

      finder = results[row[:finder_id]]
      if row[:qa_find] && finder
        finder[:caught] += 1
        finder[:points] += row[:credit].to_f
      end
      closer = results[row[:escape_actor]]
      if row[:escape] && closer
        closer[:escapes] += 1
        closer[:points] += row[:escape_points].to_f
      end
    end
    @returns.each do |row|
      event = row[:event]
      tester = results[event[:pass][:user_id]]
      next unless event[:reason] == FALSE_PASS_REASON && tester

      tester[:false_passes] += 1
      tester[:points] += row[:points].to_f
    end
    results
  end

  private

  def tester_in_scope?(id)
    @tester_ids.empty? || @tester_ids.include?(id)
  end

  def testing_entries(ids, tester_ids: @tester_ids)
    return {} if !activity_configured || ids.empty?

    scope = TimeEntry.visible(@user).where(issue_id: ids, activity_id: @activity_ids)
      .where('time_entries.spent_on <= ? AND time_entries.hours >= 0 AND time_entries.hours <= ?', @finish, Float::MAX)
    scope = scope.where(user_id: tester_ids.to_a) if tester_ids.any?
    entries = Hash.new { |hash, id| hash[id] = {} }
    scope.group(:issue_id, :user_id, :spent_on).sum(:hours).each do |(issue_id, user_id, day), hours|
      next unless hours.to_f.finite?

      (entries[issue_id][user_id] ||= []) << [day.to_date, hours.to_f, TEST_ACTIVITY]
    end
    entries
  end

  def scan_task_feedback(batch)
    history = TicketJourneyPerformance.history_for(batch.map(&:id), @finish)
    tasks = batch.filter_map do |issue|
      changes = self.class.changes(history.fetch(issue.id, []), @statuses)
      status = self.class.status_at(issue, changes, @cutoff, @statuses)
      recorded = changes.take_while { |change| change[:at] <= @cutoff }
      next unless in_scope?(status, recorded)

      [issue, self.class.feedback_days(recorded, status, @cutoff)]
    end
    assignees = assignee_ids_at_cutoff(tasks.map(&:first))
    visible_tasks = {}
    tasks.each do |issue, duration|
      assignee_id = assignees.fetch(issue.id)
      group = if assignee_id.nil?
        :unassigned
      else
        @listed_tester_ids.include?(assignee_id) ? :testers : :other
      end
      totals = @task_time_by_assignee[group]
      if duration
        totals[:days] += duration
        totals[:measured] += 1
      end
      if @user.allowed_to?(:view_time_entries, issue.project)
        visible_tasks[issue.id] = totals
        totals[:visible] += 1
      else
        totals[:unavailable] += 1
      end
    end
    testing_entries(visible_tasks.keys, tester_ids: []).each do |issue_id, by_user|
      visible_tasks.fetch(issue_id)[:hours] += by_user.values.sum { |entries| entries.sum { |_, hours, _| hours } }
    end
  end

  def task_feedback_stats(totals)
    { duration: (totals[:days] / totals[:measured] if totals[:measured].positive?),
      hours: (totals[:hours] if activity_configured && (totals[:visible].positive? || totals[:unavailable].zero?)),
      time_unavailable: totals[:unavailable] }
  end

  def assign_queue_at_cutoff
    @queue.each_slice(TicketJourneyPerformance::BATCH_SIZE) do |rows|
      assignees = assignee_ids_at_cutoff(rows.map { |row| row[:issue] })
      rows.each { |row| row[:assignee_id] = assignees.fetch(row[:issue].id) }
    end
  end

  def assignee_ids_at_cutoff(issues)
    return {} if issues.empty?

    changes = JournalDetail.joins(:journal)
      .where(property: 'attr', prop_key: 'assigned_to_id', journals: { journalized_type: 'Issue', journalized_id: issues.map(&:id) })
      .where('journals.created_on > ?', @cutoff)
      .order('journals.created_on', 'journals.id', 'journal_details.id')
      .pluck('journals.journalized_id', 'journal_details.old_value')
    previous = {}
    changes.each { |issue_id, assignee| previous[issue_id] = assignee unless previous.key?(issue_id) }
    issues.to_h do |issue|
      id = previous.fetch(issue.id, issue.assigned_to_id).to_i
      [issue.id, (id if id.positive?)]
    end
  end

  def scan(batch)
    ids = batch.map(&:id)
    history = TicketJourneyPerformance.history_for(ids, @finish, include_return_reason: true, user: @user)
    reason_id = TicketJourneyController::RETURN_REASON_CF_ID
    fields = TicketJourneyPerformance.batch_field_values(batch,
      field_ids: [reason_id, TicketJourneyController::BUG_SOURCE_CF_ID, 70, detected_field&.id].compact)
    corrections = self.class.correction_history(ids)
    selected = batch.filter_map do |issue|
      changes = self.class.changes(history.fetch(issue.id, []), @statuses)
      status = self.class.status_at(issue, changes, @cutoff, @statuses)
      recorded = changes.take_while { |change| change[:at] <= @cutoff }
      unless in_scope?(status, recorded)
        if @start && GATES.include?(status)
          weight = TicketJourney::WorkingCalendar.positive_number(field_values(fields, issue)[70])
          _, entered = self.class.gate_history(recorded)
          add_queue_ticket(issue, status, weight, entered[status])
        end
        next
      end

      [issue, status, recorded]
    end
    time_rows = testing_entries(selected.map { |issue, _, _| issue.id })
    escape_ids = selected.filter_map do |issue, _, _|
      issue.id if issue.tracker.name == 'Bug' && field_values(fields, issue)[TicketJourneyController::BUG_SOURCE_CF_ID] == 'Test Escape'
    end
    sources = escape_sources(escape_ids)
    selected.each do |issue, status, recorded|
      values = field_values(fields, issue)
      weight = TicketJourney::WorkingCalendar.positive_number(values[70])
      workflow_gates, entered = self.class.gate_history(recorded)
      gates = workflow_gates.select do |gate|
        tester_in_scope?(gate[:actor]) &&
          (@tester_ids.empty? || !@tester_roles || @tester_roles.fetch(gate[:actor], []).include?(gate[:role]))
      end
      completion = recorded.reverse.find { |event| COMPLETED.include?(event[:to]) && !COMPLETED.include?(event[:from]) }
      time_allowed = @user.allowed_to?(:view_time_entries, issue.project)
      first_return = recorded.find { |change| change[:to] == 'Returned' }
      testing = if time_allowed
        time_rows.fetch(issue.id, {}).transform_values { |entries| self.class.test_time(entries, first_return&.fetch(:at)) }
      else
        {}
      end
      row = { issue: issue, status: status, weight: weight, gates: gates, workflow_gates: workflow_gates, testing: testing,
        completed_on: completion&.fetch(:at)&.in_time_zone&.to_date }
      @dashboard_rows << row

      if !@start && GATES.include?(status)
        add_queue_ticket(issue, status, weight, entered[status])
      end
      pass_actors = gates.filter_map { |gate| gate[:actor] if gate[:role] == 'QA' && gate[:outcome] == :passed }.uniq
      @passes << row.merge(actors: pass_actors) if pass_actors.any?
      verdicts = gates.map { |gate| gate.values_at(:role, :actor) }.uniq
      @tested << row.merge(verdicts: verdicts) if verdicts.any?
      reason_visible = values.key?(reason_id)
      recorded.each do |change|
        next unless change[:to] == 'Returned'

        label = reason_visible ? change[:reason] : nil
        @return_reasons[label || 'Reason unavailable'] += 1
      end
      self.class.false_passes(recorded, reason_visible: reason_visible, include_resolved: true).each do |event|
        next unless tester_in_scope?(event[:pass][:user_id])

        audit = corrections.fetch([issue.id, event[:id]], [])
        @returns << row.merge(event: event, audit: audit, points: penalty(weight, event, audit), reason_visible: reason_visible)
      end
      add_bug(row, values, sources[issue.id]) if issue.tracker.name == 'Bug'
      if time_allowed
        testing.each do |actor, hours|
          @time.merge!(hours) { |_key, total, extra| total + extra }
          @tester_time[actor].merge!(hours) { |_key, total, extra| total + extra }
        end
      else
        @time_unavailable += 1
      end
    end
  end

  def add_queue_ticket(issue, status, weight, entered_at)
    due = issue.due_date
    @queue << { issue: issue, status: status, weight: weight, age: self.class.calendar_days(entered_at, @cutoff),
      close_to_due: due && due.between?(@finish, @finish + 3) }
  end

  def field_values(fields, issue)
    fields.fetch(issue.id).to_h { |field| [field.custom_field.id, field.value.to_s.strip.presence] }
  end

  def in_scope?(status, recorded)
    return false if status.nil?

    if @start
      completion = recorded.reverse.find { |change| COMPLETED.include?(change[:to]) && !COMPLETED.include?(change[:from]) }
      COMPLETED.include?(status) && completion && completion[:at].in_time_zone.to_date >= @start
    else
      @statuses.values.none? { |entry| entry.name.strip == status && entry.is_closed? }
    end
  end

  def penalty(weight, event, audit)
    return if !weight || event[:reason] != FALSE_PASS_REASON || !event[:pass][:user_id]

    audit.last&.excluded? ? 0 : FALSE_PASS_WEIGHT * weight
  end

  def add_bug(row, values, escape_actor)
    detected_by = values[detected_field&.id]
    finder = row[:issue].author_id
    qa_find = detected_by == 'QA' && tester_in_scope?(finder)
    escape = values[TicketJourneyController::BUG_SOURCE_CF_ID] == 'Test Escape' && tester_in_scope?(escape_actor)
    return if @tester_ids.any? && !qa_find && !escape

    eligible = !REJECTED_BUGS.include?(row[:status])
    weight = row[:weight]
    @bugs << row.merge(detected_by: detected_by, finder_id: qa_find ? finder : nil, qa_find: qa_find,
      credit: eligible && qa_find && weight ? BUG_CREDIT_WEIGHT * weight : nil,
      escape: escape, escape_actor: escape ? escape_actor : nil,
      escape_points: eligible && escape && escape_actor && weight ? TEST_ESCAPE_WEIGHT * weight : nil)
  end

  def escape_sources(ids)
    return {} if ids.empty?

    links = Hash.new { |hash, id| hash[id] = [] }
    relations = IssueRelation.where(relation_type: 'relates')
    relations.where(issue_from_id: ids).or(relations.where(issue_to_id: ids)).pluck(:issue_from_id, :issue_to_id).each do |from, to|
      links[from] << to if ids.include?(from)
      links[to] << from if ids.include?(to)
    end
    candidates = links.filter_map { |id, related| [id, related.first] if related.uniq.one? }.to_h
    sources = Issue.visible(@user).where(id: candidates.values)
      .joins(:tracker).where(trackers: { name: TECHNICAL_TRACKERS }).index_by(&:id)
    dates = @issues.where(id: candidates.keys).pluck(:id, :created_on).to_h
    history = TicketJourneyPerformance.history_for(sources.keys, @finish)
    candidates.filter_map do |bug, source_id|
      source = sources[source_id]
      next unless source && dates[bug] && source.created_on <= dates[bug]

      changes = self.class.changes(history.fetch(source_id, []), @statuses)
      next unless COMPLETED.include?(self.class.status_at(source, changes, dates[bug], @statuses))

      closure = changes.take_while { |change| change[:at] <= dates[bug] }.reverse.find do |change|
        COMPLETED.include?(change[:to]) && !COMPLETED.include?(change[:from])
      end
      [bug, closure[:user_id]] if closure && closure[:from] == 'Final Check' && closure[:user_id]
    end.to_h
  end
end
