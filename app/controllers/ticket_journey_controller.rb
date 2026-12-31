class TicketJourneyController < ApplicationController
  TICKET_OWNER_ESTIMATION_CF_ID = 56
  TICKET_OWNER_CF_ID = 57
  TICKET_ORIGINAL_SPRINT_CF_ID = 68
  COMPLEXITY_WEIGHT_CF_ID = 70
  FEATURE_IMPACT_CHECKLIST_CF_ID = 73
  SPRINT_MONTH_NUMBERS = {
    'jan' => 1, 'january' => 1,
    'feb' => 2, 'february' => 2,
    'mar' => 3, 'march' => 3,
    'apr' => 4, 'april' => 4,
    'may' => 5,
    'jun' => 6, 'june' => 6,
    'jul' => 7, 'july' => 7,
    'aug' => 8, 'august' => 8,
    'sep' => 9, 'sept' => 9, 'september' => 9,
    'oct' => 10, 'october' => 10,
    'nov' => 11, 'november' => 11,
    'dec' => 12, 'december' => 12
  }.freeze
  SPRINT_MONTH_PATTERN = SPRINT_MONTH_NUMBERS.keys.sort_by { |name| -name.length }.join('|').freeze
  BUG_SOURCE_CF_ID = 63
  BUG_IMPACT_RATING_CF_ID = 65
  RETURN_REASON_CF_ID = 66
  BUG_RELATED_PAGE_CF_NAMES = ['Bug Related Page / Module', 'Related Page / Module', 'Bug Related Page', 'Related Page', 'Related to Page', 'Related to Page (FMS)', 'Related Module', 'Page / Module', 'Module / Page'].freeze
  BUG_LEAKAGE_SOURCE_KEYWORDS = ['test escape', 'coverage gap', 'requirement gap'].freeze
  OWNER_RETURN_SORTABLE_FIELDS = %w[owner beginning_debt new_commitment total_commitment committed_points ticket_share done_committed other_done total_done completed_points returned_tickets return_rate r1 r2 r3 r4 r5 total_return_events end_debt_now_paid end_debt_still_open end_debt_total debt_ratio].freeze
  OWNER_PERFORMANCE_TRACKER_NAMES = [
    'Bug',
    'Change Request',
    'Change Request / Improvement',
    'Feature',
    'Task',
    'Task (Business Jobs)',
    'User Story'
  ].freeze
  OWNER_PERFORMANCE_EXCLUDED_STATUS_NAMES = ['New', 'On-Hold', 'Ongoing', 'Archived'].freeze
  OWNER_WORKLOAD_SORTABLE_FIELDS = %w[owner total_open technical_open task_open container_open stopped overdue priority_open no_due_date avg_age oldest_age].freeze
  AGING_RISK_SORTABLE_FIELDS = %w[group total_open bucket_0_7 bucket_8_14 bucket_15_30 bucket_31_60 bucket_60_plus stopped overdue priority_open no_due_date avg_age oldest_age].freeze
  PRIORITY_RISK_SORTABLE_FIELDS = %w[issue subject owner priority status tracker due_date age_days overdue stopped no_due_date].freeze
  CYCLE_DISTRIBUTION_SORTABLE_FIELDS = %w[group completed_count avg_cycle_hours max_cycle_hours bucket_0_2 bucket_3_7 bucket_8_14 bucket_15_30 bucket_30_plus].freeze
  CYCLE_DISTRIBUTION_GROUP_OPTIONS = {
    'family' => 'Tracker Family',
    'owner' => 'Ticket Owner',
    'tracker' => 'Tracker'
  }.freeze
  CYCLE_DISTRIBUTION_BUCKETS = [
    { key: :bucket_0_2, label: '0-2d', min_hours: 0, max_hours: 48 },
    { key: :bucket_3_7, label: '3-7d', min_hours: 48, max_hours: 168 },
    { key: :bucket_8_14, label: '8-14d', min_hours: 168, max_hours: 336 },
    { key: :bucket_15_30, label: '15-30d', min_hours: 336, max_hours: 720 },
    { key: :bucket_30_plus, label: '30d+', min_hours: 720, max_hours: nil }
  ].freeze
  AGING_RISK_GROUP_OPTIONS = {
    'owner' => 'Ticket Owner',
    'tracker' => 'Tracker',
    'status' => 'Status',
    'priority' => 'Priority'
  }.freeze
  AGING_CALCULATION_OPTIONS = {
    'development' => {
      label: 'Current owner aging (owner To Do to today)',
      description: 'Calendar days since the first recorded To Do in the current Ticket Owner’s uninterrupted assignment or an eligible reassignment while already in To Do. Tickets without a usable start date are excluded from this view.'
    },
    'planning' => {
      label: 'Planning aging (created to first To-Do)',
      description: 'Age is counted from ticket creation for open tickets that have not yet reached To-Do.'
    },
    'end_to_end' => {
      label: 'End-to-end aging (created to today)',
      description: 'Age is counted from ticket creation, including both planning and development time.'
    }
  }.freeze
  AGING_BUCKETS = [
    { key: :bucket_0_7, label: '0-7d', min: 0, max: 7 },
    { key: :bucket_8_14, label: '8-14d', min: 8, max: 14 },
    { key: :bucket_15_30, label: '15-30d', min: 15, max: 30 },
    { key: :bucket_31_60, label: '31-60d', min: 31, max: 60 },
    { key: :bucket_60_plus, label: '60d+', min: 61, max: nil }
  ].freeze
  BUG_ANALYSIS_SORTABLE_FIELDS = %w[reason beginning beginning_percent found found_percent closed closed_percent remaining remaining_percent impact_sum impact_average change_percent].freeze
  RELEASE_READINESS_SORTABLE_FIELDS = %w[name project due_date status total open done done_percent stopped overdue no_owner no_due_date priority_open risk].freeze
  DATA_QUALITY_SORTABLE_FIELDS = %w[project total_active missing_required missing_required_percent no_update_percent missing_owner_percent missing_estimation_percent time_logging_completeness_percent reliability_rank].freeze
  DATA_QUALITY_DEFAULT_STALE_DAYS = 7
  PROJECT_HEALTH_ACTIVE_STATUS_ROLES = %i[todo in_progress feedback review ready_merge final_check].freeze
  TRACKER_FAMILY_ORDER = %i[internal customer_support task container].freeze
  TRACKER_FAMILY_DEFINITIONS = {
    internal: {
      label: 'Technical Ticket Journey',
      tracker_names: ['Bug', 'Change Request', 'Change Request / Improvement', 'Feature']
    },
    customer_support: {
      label: 'Customer Support',
      tracker_names: ['Customer Support']
    },
    task: {
      label: 'Task (Business Jobs)',
      tracker_names: ['Task', 'Task (Business Jobs)']
    },
    container: {
      label: 'Container Trackers',
      tracker_names: ['Phase', 'Milestone', 'Milestones', 'Epic', 'EPIC / SDLC', 'Sprint', 'User Story']
    }
  }.freeze
  FAMILY_DURATION_KEYS = {
    internal: %i[D0 D0aug D1 D1aug D2 D2aug D3 D3aug D4 D4aug D5 D5aug D6 D6aug D7 D8 D9],
    customer_support: %i[DC0 DC1 DC2 DC3 DC4 DC5 DC6 DC7],
    task: %i[DT0 DT1 DT1aug DT2 DT2aug DT3 DT3aug DT4 DT4aug],
    container: %i[DP0 DP1 DP2 DP3]
  }.freeze
  FAMILY_COUNTER_KEYS = {
    internal: %i[C1 C2 C3 C4 C5],
    customer_support: [],
    task: %i[C1 C4 C5],
    container: []
  }.freeze
  FLOW_STATUS_ORDER = [
    'New',
    'To-Do',
    'In Progress',
    'Feedback',
    'Review',
    'Ready to Merge',
    'Final Check',
    'Returned',
    'Pending',
    'On-Hold',
    'Done / Closed',
    'Archived'
  ].freeze
  FLOW_STATUS_SEPARATOR_BEFORE = ['To-Do', 'Pending', 'Done / Closed'].freeze
  ALL_DURATION_KEYS = (FAMILY_DURATION_KEYS.values.flatten + [:ON_HOLD, :PENDING, :TOTAL, :CALENDAR_TOTAL]).freeze
  ALL_COUNTER_KEYS = %i[C1 C2 C3 C4 C5].freeze

  before_action :find_project
  before_action :authorize
  before_action :build_query, only: [:index, :pmo_control, :executive_overview, :executive_team_performance, :executive_bug_quality_risk, :executive_technical_debt, :sprint_delivery, :planning_estimation, :qa_returns, :owner_workload, :status_snapshot, :time_utilization, :aging_risk, :priority_risk, :cycle_distribution, :flow_report, :project_health, :release_readiness, :bug_analysis, :data_quality, :original_sprint, :export]
  before_action :prepare_owner_role_filter, only: [:owner_returns, :owner_workload, :flow_report]

  helper :queries

  # ---------------------------------------------------------------
  # INDEX — list all issues with computed durations
  # ---------------------------------------------------------------
  def index
    @issues_data = compute_all_durations
    @report_sections = build_report_sections(@issues_data)
    load_issue_detail(params[:issue_id])
    @detail_view_active = params[:view].to_s == 'detail'
    prepare_ticket_time_report if !@detail_view_active && @query.valid?
    if params[:time_report_export] == '1' && request.format.csv?
      return head :unprocessable_entity unless @ticket_time_report

      send_data ticket_time_report_csv,
                filename: "tickets_time_#{@project.identifier}_#{User.current.today}.csv",
                type: 'text/csv; charset=utf-8', disposition: 'attachment'
    end
  end

  # ---------------------------------------------------------------
  # PMO CONTROL - executive project control snapshot
  # ---------------------------------------------------------------
  def pmo_control
    build_query_from(pmo_control_default_query_params, use_default_query: false)
    @data_quality_stale_days = data_quality_stale_days_param
    @pmo_control_report = compute_pmo_control_report
  end

  # ---------------------------------------------------------------
  # EXECUTIVE OVERVIEW - CEO-focused summary above operational reports
  # ---------------------------------------------------------------
  def executive_overview
    build_query_from(executive_overview_query_params, use_default_query: false)
    @executive_period_key, @executive_start_date, @executive_end_date = executive_period_dates
    @issues_data = compute_all_durations
    @executive_overview_report = compute_executive_overview_report(@issues_data, @executive_start_date, @executive_end_date)
  end

  def executive_team_performance
    build_query_from(executive_team_performance_query_params, use_default_query: false)
    @executive_period_key, @executive_start_date, @executive_end_date = executive_period_dates
    @sprint_options = sprint_delivery_sprints
    @selected_sprint = selected_sprint(@sprint_options)
    @issues_data = compute_all_durations
    @executive_team_report = compute_executive_team_performance_report(@issues_data, @executive_start_date, @executive_end_date, @selected_sprint)
  end

  def executive_bug_quality_risk
    build_query_from(default_tracker_query_params(bug_tracker_ids, base_params: all_status_query_params), use_default_query: false)
    @executive_period_key, @executive_start_date, @executive_end_date = executive_period_dates
    @bug_start_date = @executive_start_date
    @bug_end_date = @executive_end_date
    @issues_data = compute_all_durations
    @executive_bug_quality_report = compute_executive_bug_quality_risk_report(@issues_data, @executive_start_date, @executive_end_date)
  end

  def executive_technical_debt
    build_query_from(executive_technical_debt_query_params, use_default_query: false)
    @executive_period_key, @executive_start_date, @executive_end_date = executive_period_dates
    @data_quality_stale_days = data_quality_stale_days_param
    @sprint_options = sprint_delivery_sprints
    @selected_sprint = selected_sprint(@sprint_options)
    @executive_technical_debt_report = compute_executive_technical_debt_report(@selected_sprint, @executive_start_date, @executive_end_date)
  end

  # ---------------------------------------------------------------
  # SPRINT DELIVERY - sprint commitment, completion, and carry-over
  # ---------------------------------------------------------------
  def sprint_delivery
    tracker_ids = Tracker.where(name: TRACKER_FAMILY_DEFINITIONS[:internal][:tracker_names] + ['User Story']).pluck(:id)
    query_params = default_tracker_query_params(tracker_ids, base_params: sprint_delivery_query_params)
    build_query_from(query_params, use_default_query: false)
    @sprint_options = sprint_delivery_sprints
    @selected_sprint = selected_sprint(@sprint_options)
    @sprint_delivery_report = safe_compute_sprint_delivery_report(@selected_sprint, context: 'Sprint Delivery')
  end

  # ---------------------------------------------------------------
  # PLANNING & ESTIMATION - sprint planning accuracy and commitment health
  # ---------------------------------------------------------------
  def planning_estimation
    build_query_from(sprint_delivery_query_params, use_default_query: false)
    @sprint_options = sprint_delivery_sprints
    @selected_sprint = selected_sprint(@sprint_options)
    @planning_estimation_report = compute_planning_estimation_report(@selected_sprint)
  end

  # ---------------------------------------------------------------
  # TICKET OWNER PERFORMANCE — commitments, delivery, activity, idle, and rework
  # ---------------------------------------------------------------
  def owner_returns
    build_query_from(owner_performance_query_params, use_default_query: false)
    @owner_period_start, @owner_period_end = owner_performance_period_dates
    @include_locked_owner_users = include_locked_owner_users_param
    @selected_owner_user_id = params[:owner_user_id].presence
    @owner_users = owner_performance_owner_options(
      role_id: @selected_owner_role&.id,
      include_locked_users: @include_locked_owner_users
    )
    unless @owner_users.any? { |_name, value| value.to_s == @selected_owner_user_id.to_s }
      selected_principal = Principal.find_by(id: @selected_owner_user_id) if @selected_owner_user_id && @selected_owner_role.nil?
      if selected_principal && (@include_locked_owner_users || !locked_ticket_owner_value?(@selected_owner_user_id))
        @owner_users << [selected_principal.name, @selected_owner_user_id.to_s]
      else
        @selected_owner_user_id = nil
      end
    end
    @owner_performance_report = compute_ticket_owner_performance_report(
      @owner_period_start,
      @owner_period_end,
      role_id: @selected_owner_role&.id,
      owner_user_id: @selected_owner_user_id,
      include_locked_users: @include_locked_owner_users
    )
    historical_owner_options = Array(@owner_performance_report[:delivery_rows]).filter_map do |row|
      next if row[:owner_value].blank?

      [row[:owner], row[:owner_value].to_s]
    end
    @owner_users = (@owner_users + historical_owner_options)
                   .uniq { |_name, value| value }
                   .sort_by { |name, _value| name.to_s.downcase }
  end

  # ---------------------------------------------------------------
  # REWORK ANALYSIS - return behavior, rework effort, and first-pass view
  # ---------------------------------------------------------------
  def qa_returns
    build_query_from(default_closed_status_query_params, use_default_query: false)
    @issues_data = compute_all_durations
    @qa_returns_report = compute_qa_returns_report(@issues_data)
  end

  # Lifetime returns: advancing or completing a ticket never resets its count.
  def consecutive_returns
    build_query_from(flow_report_query_params, use_default_query: false)
    @minimum_returns = minimum_returns_param(params[:minimum_returns])
    @consecutive_return_rows = []
    @return_ticket_count = 0
    return unless @query.valid?

    issues = dashboard_query_issues(
      order: "#{Issue.table_name}.id DESC",
      include: [:status, :author, :tracker, { custom_values: :custom_field }]
    )
    issues = filter_sprint_drilldown_issues(issues)
    transitions = load_transitions(issues)
    report = consecutive_returns_report(issues, transitions, @minimum_returns)
    @return_ticket_count = report[:ticket_count]
    @consecutive_return_rows = report[:rows]
  end

  # ---------------------------------------------------------------
  # OWNER WORKLOAD - current open workload by ticket owner
  # ---------------------------------------------------------------
  def owner_workload
    @owner_workload_rows, @owner_workload_totals = compute_owner_workload_report(role_id: @selected_owner_role&.id)
  end

  def status_snapshot
    @snapshot_at = status_snapshot_time_param
    @snapshot_at_input = status_snapshot_input_value(@snapshot_at)
    @status_snapshot_report = compute_status_snapshot_report(@snapshot_at)
  end

  # ---------------------------------------------------------------
  # TIME UTILIZATION & SCOPE CONTROL - spent time and scope mix
  # ---------------------------------------------------------------
  def time_utilization
    build_query_from(all_status_query_params, use_default_query: false)
    @time_start_date, @time_end_date = time_utilization_period_dates
    @time_utilization_report = compute_time_utilization_report(@time_start_date, @time_end_date)
  end

  # ---------------------------------------------------------------
  # AGING / SLA RISK - current open issue age buckets and risk flags
  # ---------------------------------------------------------------
  def aging_risk
    build_query_from(bug_tracker_query_params, use_default_query: false) if params[:support_section].to_s == 'bug_analysis'
    @aging_group_by = aging_group_by_param
    @aging_calculation = aging_calculation_param
    @aging_risk_rows, @aging_risk_totals = compute_aging_risk_report(@aging_group_by, @aging_calculation)
  end

  # ---------------------------------------------------------------
  # PRIORITY / SLA RISK - urgent/immediate open ticket risk
  # ---------------------------------------------------------------
  def priority_risk
    build_query_from(bug_tracker_query_params(base_params: all_status_query_params), use_default_query: false) if params[:support_section].to_s == 'bug_analysis'
    @priority_risk_rows, @priority_owner_rows, @priority_risk_totals = compute_priority_risk_report
    @priority_impact_page_rows = priority_impact_page_rows(@priority_risk_rows)
  end

  # ---------------------------------------------------------------
  # CYCLE DISTRIBUTION - completed ticket cycle time distribution
  # ---------------------------------------------------------------
  def cycle_distribution
    build_query_from(ActionController::Parameters.new(completed_status_query_params))
    @cycle_group_by = cycle_distribution_group_by_param
    @issues_data = compute_all_durations
    @cycle_distribution_rows, @cycle_distribution_totals, @cycle_slowest_items = compute_cycle_distribution_report(@issues_data, @cycle_group_by)
  end

  # ---------------------------------------------------------------
  # FLOW REPORT - status/tracker snapshot trend over a date range
  # ---------------------------------------------------------------
  def flow_report
    build_query_from(flow_report_query_params, use_default_query: false)
    @flow_start_date, @flow_end_date = flow_period_dates
    @flow_dates = flow_snapshot_dates(@flow_start_date, @flow_end_date)
    @flow_issues = flow_report_issues
    @flow_status_rows = []
    @flow_tracker_rows = []
    @flow_return_reason_rows = []
    @flow_summary = { issues: 0, snapshots: @flow_dates.size, start_total: 0, end_total: 0 }

    if @query&.valid?
      @flow_status_rows, @flow_tracker_rows, @flow_summary = compute_flow_trends(@flow_issues, @flow_dates)
      @flow_return_reason_rows = compute_flow_return_reason_rows(@flow_issues)
    end
  end

  # ---------------------------------------------------------------
  # PROJECT HEALTH - high-level open ticket health snapshot
  # ---------------------------------------------------------------
  def project_health
    @project_health_report = compute_project_health_report
  end

  # ---------------------------------------------------------------
  # RELEASE READINESS - target version / release readiness snapshot
  # ---------------------------------------------------------------
  def release_readiness
    build_query_from(default_tracker_query_params(technical_tracker_ids, base_params: all_status_query_params), use_default_query: false)
    @release_readiness_report = compute_release_readiness_report
  end

  # ---------------------------------------------------------------
  # BUG ANALYSIS - periodic bug movement by bug source
  # ---------------------------------------------------------------
  def bug_analysis
    build_query_from(bug_tracker_query_params(base_params: all_status_query_params), use_default_query: false)
    @bug_start_date, @bug_end_date = bug_analysis_period_dates
    @bug_analysis_rows, @bug_analysis_totals, @bug_impact_summary_rows, @bug_related_page_rows, @bug_critical_open_rows, @bug_closed_analysis_report = compute_bug_analysis_report(@bug_start_date, @bug_end_date)
  end

  # ---------------------------------------------------------------
  # DATA QUALITY - ticket quality and data discipline snapshot
  # ---------------------------------------------------------------
  def data_quality
    build_query_from(data_quality_query_params, use_default_query: false)
    @data_quality_stale_days = data_quality_stale_days_param
    @data_quality_report = compute_data_quality_report
  end

  def original_sprint
    @original_sprint_report = compute_original_sprint_report
  end

  # ---------------------------------------------------------------
  # SHOW — single issue detail
  # ---------------------------------------------------------------
  def show
    issue = Issue.visible(User.current).includes(:status, :author, :assigned_to, :tracker).find(params[:id])
    return render_403 unless issue.project == @project

    redirect_to ticket_journey_path(@project, issue_id: issue.id, view: 'detail')
  end

  def return_reason_assignment
    issue = Issue.visible(User.current).where(project_id: project_and_subproject_ids).find(params[:issue_id])
    return render_403 unless [@project, issue.project].all? { |project| User.current.allowed_to?(:view_ticket_journey, project) && User.current.allowed_to?(:manage_return_reason_assignments, project) }

    error = TicketJourneyReturnReasonAssignment.assign(issue, detail_id: params[:journal_detail_id],
      reason: params[:return_reason], explanation: params[:explanation])
    flash[error ? :error : :notice] = error || 'Historical return reason saved.'
    redirect_to ticket_journey_path(@project, issue_id: issue.id, view: 'detail', anchor: 'return-history'), status: :see_other
  end
  # ---------------------------------------------------------------
  # EXPORT — CSV download
  # ---------------------------------------------------------------
  def export
    @issues_data = compute_all_durations
    @report_sections = build_report_sections(@issues_data)
    respond_to do |format|
      format.csv do
        send_data generate_csv(@report_sections),
                  filename:     "ticket_journey_#{@project.identifier}_#{Date.today}.csv",
                  type:         'text/csv; charset=utf-8',
                  disposition:  'attachment'
      end
    end
  end

  private

  def prepare_ticket_time_report
    issues = @issues_data.map { |item| item[:issue] }.uniq(&:id)
    # Direct entries only, across all dates, restricted by Redmine's visibility.
    grouped_hours = TimeEntry.visible(User.current).where(issue_id: issues.map(&:id))
                             .group(:issue_id, :activity_id).sum(:hours)
    activity_ids = @project.activities.pluck(:id) | grouped_hours.keys.map(&:last)
    @ticket_time_activities = TimeEntryActivity.where(id: activity_ids).order(:position, :name).to_a
    requested = params[:time_activity_id].to_s
    @ticket_time_activity = @ticket_time_activities.find { |activity| activity.id.to_s == requested }
    if requested.present? && requested != 'all' && !@ticket_time_activity
      flash.now[:warning] = 'The selected activity is unavailable. Showing all activities.'
    end
    allowed_projects = Project.where(id: issues.map(&:project_id).uniq).select do |project|
      User.current.allowed_to?(:view_time_entries, project)
    end.map(&:id).to_set
    @ticket_time_report = build_ticket_time_report(issues, grouped_hours, @ticket_time_activity&.id, allowed_projects)
  end

  def ticket_time_estimate(value)
    return nil if value.blank?

    hours = Float(value.to_s.tr(',', '.'))
    hours if hours.finite? && hours.positive?
  rescue ArgumentError, TypeError
    nil
  end

  def build_ticket_time_report(issues, grouped_hours, activity_id, allowed_projects)
    spent = Hash.new(0.0)
    activity_spent = Hash.new(0.0)
    grouped_hours.each do |(issue_id, entry_activity_id), hours|
      spent[issue_id] += hours.to_f
      activity_spent[issue_id] += hours.to_f if activity_id.nil? || entry_activity_id == activity_id
    end
    rows = issues.uniq(&:id).map do |issue|
      dev_value = issue.visible_custom_field_values.find { |value| value.custom_field.id == TICKET_OWNER_ESTIMATION_CF_ID }
      pm = ticket_time_estimate(issue.estimated_hours)
      can_view_time = allowed_projects.include?(issue.project_id)
      hours = spent[issue.id] if can_view_time
      {
        issue: issue, dev_estimate: ticket_time_estimate(dev_value&.value), pm_estimate: pm,
        spent: hours, activity_spent: (activity_spent[issue.id] if can_view_time),
        ratio: (hours / pm * 100.0 if pm && can_view_time)
      }
    end
    eligible = rows.select { |row| row[:pm_estimate] && !row[:spent].nil? }
    pm_total = eligible.sum { |row| row[:pm_estimate] }
    totals = %i[dev_estimate pm_estimate spent activity_spent].to_h do |key|
      values = rows.filter_map { |row| row[key] }
      [key, values.any? ? values.sum : nil]
    end
    totals[:ratio] = eligible.sum { |row| row[:spent] } / pm_total * 100.0 if pm_total.positive?
    {
      rows: rows, totals: totals, ratio_excluded: rows.size - eligible.size,
      missing_dev: rows.count { |row| row[:dev_estimate].nil? },
      missing_pm: rows.count { |row| row[:pm_estimate].nil? },
      hidden_time: rows.count { |row| row[:spent].nil? }
    }
  end

  def ticket_time_report_csv
    require 'csv'
    columns = view_context.visible_native_query_columns(@query)
    activity_label = @ticket_time_activity&.name || 'All activities'
    numeric_keys = %i[dev_estimate pm_estimate spent ratio activity_spent]
    CSV.generate(encoding: 'UTF-8') do |csv|
      csv << ['Issue', 'Subject', *columns.map(&:caption), 'Dev. Estimate (h)', 'PM Estimate (h)',
              'Time Spent (h; lifetime)', 'Spent / PM Estimate (%)', "Time Spent on Activity (h; lifetime): #{activity_label}"]
      @ticket_time_report[:rows].each do |row|
        issue = row[:issue]
        csv << [issue.id, issue.subject, *columns.map { |column| view_context.csv_content(column, issue) },
                *numeric_keys.map { |key| row[key]&.round(2) }]
      end
      csv << ['Total', nil, *Array.new(columns.size), *numeric_keys.map { |key| @ticket_time_report[:totals][key]&.round(2) }]
      csv << ["Total ratio excludes #{@ticket_time_report[:ratio_excluded]} tickets without a positive PM estimate or permission to view time."]
      csv << ["Missing/invalid estimates: Dev #{@ticket_time_report[:missing_dev]}, PM #{@ticket_time_report[:missing_pm]}. Time unavailable for #{@ticket_time_report[:hidden_time]} tickets."]
    end
  end

  def executive_placeholder(active_tab:, title:, subtitle:, source_reports:)
    @executive_active_tab = active_tab
    @executive_placeholder_title = title
    @executive_placeholder_subtitle = subtitle
    @executive_placeholder_sources = source_reports
    render :executive_placeholder
  end

  def executive_period_dates
    requested_key = params[:exec_period].presence || 'last_month'
    today = User.current.today
    last_month = today.prev_month

    dates =
      case requested_key
      when 'last_3_months'
        [(today - 3.months).to_date, today]
      when 'custom'
        [
          parse_report_date(params[:exec_start_date]) || last_month.beginning_of_month,
          parse_report_date(params[:exec_end_date]) || last_month.end_of_month
        ]
      else
        requested_key = 'last_month'
        [last_month.beginning_of_month, last_month.end_of_month]
      end

    start_date, end_date = dates
    start_date, end_date = end_date, start_date if start_date > end_date
    [requested_key, start_date, end_date]
  end

  def compute_executive_overview_report(issues_data, start_date, end_date)
    items = Array(issues_data)
    completed_items = executive_completed_items(items, start_date, end_date)
    completed_issue_ids = completed_items.map { |item| item[:issue].id }
    completed_cycle_hours = completed_items.filter_map { |item| completed_cycle_time_hours(item) || item[:durations][:TOTAL].to_f.presence }
    average_closure_hours = average_number(completed_cycle_hours)
    bug_rows, bug_totals, = compute_bug_analysis_report(start_date, end_date, use_query: true)
    qa_report = compute_qa_returns_report(completed_items)
    completed_logged_hours_by_issue = planning_time_entry_hours_by_issue(completed_issue_ids, start_date, end_date)
    completed_logged_hours = completed_logged_hours_by_issue.values.sum
    rework_issue_ids = Array(qa_report[:drilldowns][:tickets_with_returns]).map(&:to_i)
    completed_logged_issue_ids = completed_logged_hours_by_issue.keys.map(&:to_i)
    rework_logged_hours = completed_logged_hours_by_issue.slice(*rework_issue_ids).values.sum
    work_logged_hours = [completed_logged_hours - rework_logged_hours, 0.0].max
    technical_debt_rows = executive_technical_debt_project_rows(end_date)
    technical_debt_count = technical_debt_rows.sum { |row| row[:count].to_i }

    {
      period_start: start_date,
      period_end: end_date,
      completed_issue_ids: completed_issue_ids,
      kpis: {
        throughput: completed_items.size,
        bug_burndown_rate: bug_burndown_rate(bug_totals),
        average_closure_hours: average_closure_hours,
        average_logged_hours_per_completed: ratio(completed_logged_hours, completed_items.size),
        work_rework_ratio: qa_report[:totals][:rework_ratio],
        work_logged_hours: work_logged_hours,
        rework_logged_hours: rework_logged_hours,
        rework_logged_ratio: ratio(rework_logged_hours, completed_logged_hours),
        technical_debt_count: technical_debt_count
      },
      cycle_by_tracker_rows: executive_cycle_by_tracker_rows(completed_items, completed_logged_hours_by_issue),
      work_rework_rows: executive_work_rework_rows(qa_report, work_logged_hours, rework_logged_hours),
      bug_trend_rows: executive_bug_trend_rows(items, start_date, end_date),
      technical_debt_rows: technical_debt_rows,
      links: {
        throughput: completed_issue_ids,
        bugs: bug_totals[:remaining_issue_ids] || [],
        rework: qa_report[:drilldowns][:tickets_with_returns] || [],
        logged_work: completed_logged_issue_ids - rework_issue_ids,
        logged_rework: completed_logged_issue_ids & rework_issue_ids,
        technical_debt: technical_debt_rows.flat_map { |row| row[:issue_ids] }
      }
    }
  end

  def average_number(values)
    values = Array(values).map(&:to_f).select(&:positive?)
    return 0.0 if values.empty?

    values.sum / values.size
  end

  def bug_burndown_rate(bug_totals)
    found = bug_totals[:found].to_i
    closed = bug_totals[:closed].to_i
    return 0.0 if found.zero?

    closed.to_f / found.to_f
  end

  def executive_cycle_by_tracker_rows(completed_items, logged_hours_by_issue = {})
    completed_items.group_by { |item| item[:issue].tracker&.name.presence || 'No Tracker' }
                   .map do |tracker, tracker_items|
      cycle_hours = tracker_items.filter_map { |item| completed_cycle_time_hours(item) || item[:durations][:TOTAL].to_f.presence }
      issue_ids = tracker_items.map { |item| item[:issue].id }
      logged_hours = issue_ids.sum { |issue_id| logged_hours_by_issue[issue_id].to_f }
      {
        tracker: tracker,
        count: tracker_items.size,
        total_cycle_hours: cycle_hours.sum,
        avg_cycle_hours: average_number(cycle_hours),
        total_logged_hours: logged_hours,
        avg_logged_hours: ratio(logged_hours, tracker_items.size),
        issue_ids: issue_ids
      }
    end.sort_by { |row| [-row[:avg_cycle_hours].to_f, row[:tracker].to_s.downcase] }
  end

  def executive_work_rework_rows(qa_report, work_logged_hours = 0.0, rework_logged_hours = 0.0)
    totals = qa_report[:totals]
    total_duration_hours = totals[:total_duration_hours].to_f
    total_logged_hours = work_logged_hours.to_f + rework_logged_hours.to_f
    [
      {
        label: 'Work Time',
        duration_hours: totals[:total_work_hours].to_f,
        duration_share: ratio(totals[:total_work_hours], total_duration_hours),
        spent_hours: work_logged_hours.to_f,
        spent_share: ratio(work_logged_hours, total_logged_hours),
        issue_ids: qa_report[:drilldowns][:done_tickets] || []
      },
      {
        label: 'Rework Time',
        duration_hours: totals[:total_rework_hours].to_f,
        duration_share: ratio(totals[:total_rework_hours], total_duration_hours),
        spent_hours: rework_logged_hours.to_f,
        spent_share: ratio(rework_logged_hours, total_logged_hours),
        issue_ids: qa_report[:drilldowns][:tickets_with_returns] || []
      },
      {
        label: 'Total',
        duration_hours: total_duration_hours,
        duration_share: total_duration_hours.positive? ? 1.0 : 0.0,
        spent_hours: total_logged_hours,
        spent_share: total_logged_hours.positive? ? 1.0 : 0.0,
        issue_ids: qa_report[:drilldowns][:done_tickets] || []
      }
    ]
  end

  def executive_bug_trend_rows(items, start_date, end_date)
    bug_issues = items.map { |item| item[:issue] }.select { |issue| issue.tracker&.name == 'Bug' }
    cursor = start_date.beginning_of_month
    rows = []

    while cursor <= end_date
      range_start = [cursor, start_date].max
      range_end = [cursor.end_of_month, end_date].min
      rows << {
        period: cursor.strftime('%b %Y'),
        found: bug_issues.count { |issue| issue.created_on.to_date.between?(range_start, range_end) },
        resolved: bug_issues.count { |issue| issue.closed_on.present? && issue.closed_on.to_date.between?(range_start, range_end) }
      }
      cursor = cursor.next_month
    end

    rows
  end

  def executive_technical_debt_project_rows(snapshot_date = User.current.today)
    issues = executive_technical_debt_candidate_issues
    status_changes = load_attribute_changes(issues.map(&:id), 'status_id')
    closed_status_ids = IssueStatus.where(is_closed: true).pluck(:id).map(&:to_s)
    debt_issues = executive_debt_open_at(issues, status_changes, snapshot_date, closed_status_ids)
    debt_issues.group_by(&:project)
               .map do |project, project_issues|
      {
        project: project&.name || '-',
        count: project_issues.size,
        issue_ids: project_issues.map(&:id)
      }
    end.sort_by { |row| [-row[:count].to_i, row[:project].to_s.downcase] }
  end

  def compute_executive_team_performance_report(issues_data, start_date, end_date, sprint)
    items = Array(issues_data)
    completed_items = executive_completed_items(items, start_date, end_date)
    completed_cycle_hours = completed_items.filter_map { |item| completed_cycle_time_hours(item) || item[:durations][:TOTAL].to_f.presence }
    completed_issue_ids = completed_items.map { |item| item[:issue].id }
    completed_logged_hours_by_issue = planning_time_entry_hours_by_issue(completed_issue_ids, start_date, end_date)
    qa_report = compute_qa_returns_report(completed_items)
    returned_issue_ids = completed_items.select { |item| item_total_returns(item).positive? }.map { |item| item[:issue].id }
    rework_spent_hours = completed_logged_hours_by_issue.slice(*returned_issue_ids).values.sum
    sprint_report = safe_compute_sprint_delivery_report(sprint, context: 'Executive Team Performance')
    time_report = compute_time_utilization_report(start_date, end_date)
    workload_rows, workload_totals = compute_owner_workload_report
    owner_rows = executive_team_owner_rows(completed_items, sprint_report[:owner_rows], time_report[:owner_rows], workload_rows, completed_logged_hours_by_issue)

    {
      period_start: start_date,
      period_end: end_date,
      sprint: sprint,
      kpis: {
        owners: owner_rows.size,
        throughput: completed_items.size,
        average_commitment_reliability: ratio(sprint_report.dig(:totals, :completed).to_i, sprint_report.dig(:totals, :committed).to_i),
        return_events: qa_report.dig(:totals, :return_events).to_i,
        rework_hours: qa_report.dig(:totals, :total_rework_hours).to_f,
        rework_spent_hours: rework_spent_hours,
        average_cycle_hours: average_number(completed_cycle_hours),
        average_spent_hours: ratio(completed_logged_hours_by_issue.values.sum, completed_items.size),
        open_workload: workload_totals[:total_open].to_i
      },
      owner_rows: owner_rows,
      commitment_rows: executive_team_commitment_rows(sprint_report[:owner_rows]),
      return_rows: owner_rows.select { |row| row[:return_events].to_i.positive? || row[:rework_hours].to_f.positive? || row[:rework_spent_hours].to_f.positive? }
                            .sort_by { |row| [-row[:return_events].to_i, -row[:rework_hours].to_f, -row[:rework_spent_hours].to_f, row[:owner].to_s.downcase] },
      time_rows: Array(time_report[:owner_rows]),
      workload_rows: workload_rows
    }
  end

  def executive_completed_items(items, start_date, end_date)
    items.select do |item|
      closed_on = item[:issue].closed_on
      closed_on.present? && closed_on.to_date.between?(start_date, end_date)
    end
  end

  def executive_team_owner_rows(completed_items, sprint_owner_rows, time_owner_rows, workload_rows, completed_logged_hours_by_issue = {})
    sprint_by_owner = executive_index_owner_rows(sprint_owner_rows)
    time_by_owner = executive_index_owner_rows(time_owner_rows)
    workload_by_owner = executive_index_owner_rows(workload_rows)
    completed_by_owner = completed_items.group_by { |item| ticket_owner_info(item[:issue]) }
    owner_keys = (
      completed_by_owner.keys +
      Array(sprint_owner_rows).map { |row| [row[:owner_value], row[:owner]] } +
      Array(time_owner_rows).map { |row| [row[:owner_value], row[:owner]] } +
      Array(workload_rows).map { |row| [row[:owner_value], row[:owner]] }
    ).uniq

    owner_keys.map do |owner_value, owner_name|
      owner_items = completed_by_owner[[owner_value, owner_name]] || []
      cycle_hours = owner_items.filter_map { |item| completed_cycle_time_hours(item) || item[:durations][:TOTAL].to_f.presence }
      qa_rows = qa_rework_rows(owner_items)
      owner_returned_issue_ids = owner_items.select { |item| item_total_returns(item).positive? }.map { |item| item[:issue].id }
      time_row = executive_find_owner_row(time_by_owner, owner_value, owner_name)
      sprint_row = executive_find_owner_row(sprint_by_owner, owner_value, owner_name)
      workload_row = executive_find_owner_row(workload_by_owner, owner_value, owner_name)

      {
        owner_value: owner_value,
        owner: owner_name.presence || 'Unassigned',
        throughput: owner_items.size,
        issue_ids: owner_items.map { |item| item[:issue].id },
        avg_cycle_hours: average_number(cycle_hours),
        return_events: owner_items.sum { |item| item_total_returns(item) },
        returned_tickets: owner_items.count { |item| item_total_returns(item).positive? },
        rework_hours: qa_rows.sum { |row| row[:hours].to_f },
        rework_spent_hours: completed_logged_hours_by_issue.slice(*owner_returned_issue_ids).values.sum,
        committed: sprint_row&.fetch(:committed, 0).to_i,
        completed: sprint_row&.fetch(:completed, 0).to_i,
        commitment_rate: sprint_row&.fetch(:completion_rate, 0.0).to_f,
        spent_hours: time_row&.fetch(:spent_hours, 0.0).to_f,
        spent_share: time_row&.fetch(:share, 0.0).to_f,
        sprint_hours: time_row&.fetch(:sprint_hours, 0.0).to_f,
        general_hours: time_row&.fetch(:general_hours, 0.0).to_f,
        container_hours: time_row&.fetch(:container_hours, 0.0).to_f,
        open_workload: workload_row&.fetch(:total_open, 0).to_i,
        stopped: workload_row&.fetch(:stopped, 0).to_i,
        overdue: workload_row&.fetch(:overdue, 0).to_i
      }
    end.sort_by { |row| [-row[:throughput].to_i, -row[:spent_hours].to_f, row[:owner].to_s.downcase] }
  end

  def executive_team_commitment_rows(owner_rows)
    Array(owner_rows).map do |row|
      row.merge(owner: row[:owner].presence || 'Unassigned')
    end.sort_by { |row| [row[:completion_rate].to_f, -row[:committed].to_i, row[:owner].to_s.downcase] }
  end

  def executive_index_owner_rows(rows)
    Array(rows).each_with_object({}) do |row, memo|
      memo[[:value, row[:owner_value].to_s]] = row if row[:owner_value].present?
      memo[[:name, row[:owner].to_s.downcase]] = row if row[:owner].present?
    end
  end

  def executive_find_owner_row(index, owner_value, owner_name)
    index[[:value, owner_value.to_s]] || index[[:name, owner_name.to_s.downcase]]
  end

  def compute_executive_bug_quality_risk_report(issues_data, start_date, end_date)
    bug_rows, bug_totals, impact_rows, related_page_rows, critical_open_rows, closed_report = compute_bug_analysis_report(start_date, end_date, use_query: true)
    important_closed = executive_important_closed_bug_rows(start_date, end_date)

    {
      period_start: start_date,
      period_end: end_date,
      kpis: {
        bug_burndown_rate: bug_burndown_rate(bug_totals),
        important_bugs_open: critical_open_rows.size,
        avg_days_to_close_important_bugs: TicketJourneyPeriodicTime.mean(important_closed.filter_map { |row| row[:days_to_close] }),
        avg_bug_impact_rating: bug_totals[:impact_average].to_f,
        ending_bugs: bug_totals[:remaining].to_i,
        escaped_bugs: bug_totals[:escaped].to_i
      },
      bug_rows: bug_rows,
      bug_totals: bug_totals,
      impact_rows: impact_rows,
      related_page_rows: related_page_rows,
      critical_open_rows: critical_open_rows,
      closed_report: closed_report,
      important_closed_rows: important_closed,
      bug_trend_rows: executive_bug_trend_rows(Array(issues_data), start_date, end_date),
      bug_source_histograms: executive_bug_source_histograms(bug_rows),
      important_project_module_rows: executive_important_project_module_rows(critical_open_rows, important_closed)
    }
  end

  def executive_bug_source_histograms(bug_rows)
    [
      { title: 'Resolved Bugs During Period', count_key: :closed, percent_key: :closed_percent },
      { title: 'Created Bugs During Period', count_key: :found, percent_key: :found_percent },
      { title: 'Bugs at End of Period', count_key: :remaining, percent_key: :remaining_percent }
    ].map do |scope|
      rows = Array(bug_rows).select { |row| row[scope[:count_key]].to_i.positive? }
                            .sort_by { |row| [-row[scope[:count_key]].to_i, row[:reason].to_s.downcase] }

      scope.merge(rows: rows)
    end
  end

  def executive_important_closed_bug_rows(start_date, end_date)
    bugs =
      if @query&.valid?
        dashboard_query_issues(
          order: "#{Issue.table_name}.id ASC",
          include: [:status, :tracker, :priority, { custom_values: :custom_field }]
        ).select { |issue| issue.tracker&.name == 'Bug' }
      else
        []
      end

    important = bugs.select do |issue|
      TicketJourneyPerformance.aging_eligible?(issue.status&.name) && issue.closed_on.present? &&
        issue.closed_on.in_time_zone.to_date.between?(start_date, end_date) &&
        (issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i >= 3 || priority_performance_ticket?(issue))
    end
    durations = ticket_owner_durations(important, end_date, completed: true)
    important.map do |issue|
      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        project: issue.project&.name || '-',
        page_module: bug_related_page_value(issue).presence || '-',
        source: issue.custom_value_for(BUG_SOURCE_CF_ID)&.value.presence || '-',
        impact_rating: issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i,
        days_to_close: durations[issue.id]
      }
    end.sort_by { |row| [row[:days_to_close].nil? ? 1 : 0, -row[:days_to_close].to_i, row[:project].to_s.downcase, row[:issue_id].to_i] }
  end

  def executive_important_project_module_rows(critical_open_rows, important_closed_rows)
    groups = Hash.new do |hash, key|
      hash[key] = {
        project: key.first,
        page_module: key.last,
        ending_count: 0,
        resolved_count: 0,
        high_risk: 0,
        issue_ids: []
      }
    end

    Array(critical_open_rows).each do |row|
      key = [row[:issue]&.project&.name || '-', row[:page_module].presence || '-']
      groups[key][:ending_count] += 1
      groups[key][:high_risk] += 1 if row[:risk] == 'High'
      groups[key][:issue_ids] << row[:issue_id]
    end

    Array(important_closed_rows).each do |row|
      key = [row[:project].presence || '-', row[:page_module].presence || '-']
      groups[key][:resolved_count] += 1
      groups[key][:issue_ids] << row[:issue_id]
    end

    groups.values.map do |row|
      row.merge(
        total_count: row[:ending_count].to_i + row[:resolved_count].to_i,
        issue_ids: row[:issue_ids].compact.uniq
      )
    end.sort_by { |row| [-row[:total_count].to_i, -row[:resolved_count].to_i, -row[:ending_count].to_i, row[:project].to_s.downcase, row[:page_module].to_s.downcase] }
  end

  def executive_critical_bug_project_rows(critical_open_rows)
    Array(critical_open_rows).group_by { |row| row[:issue]&.project&.name || '-' }
                         .map do |project, rows|
      {
        project: project,
        count: rows.size,
        high_risk: rows.count { |row| row[:risk] == 'High' },
        avg_impact: average_number(rows.map { |row| row[:impact_rating].is_a?(Integer) ? row[:impact_rating] : nil }),
        issue_ids: rows.map { |row| row[:issue_id] }
      }
    end.sort_by { |row| [-row[:high_risk].to_i, -row[:count].to_i, row[:project].to_s.downcase] }
  end

  def compute_executive_technical_debt_report(sprint, start_date, end_date)
    sprint_report = sprint ? safe_compute_sprint_delivery_report(sprint, context: 'Executive Technical Debt') : nil
    candidate_issues = executive_technical_debt_candidate_issues
    issue_ids = candidate_issues.map(&:id)
    status_changes = load_attribute_changes(issue_ids, 'status_id')
    closed_status_ids = IssueStatus.where(is_closed: true).pluck(:id).map(&:to_s)
    status_names = IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)
    beginning_debt_issues = executive_debt_open_at(candidate_issues, status_changes, start_date, closed_status_ids)
    debt_issues = executive_debt_open_at(candidate_issues, status_changes, end_date, closed_status_ids)
    new_debt_issues = executive_new_debt_issues(candidate_issues, status_changes, start_date, end_date, closed_status_ids)
    resolved_debt_items = executive_resolved_debt_items(candidate_issues, closed_status_ids, start_date, end_date)
    stopped_issues = debt_issues.select { |issue| paused_status?(executive_issue_status_name_at(issue, status_changes, end_date, status_names)) }
    overdue_issues = debt_issues
    not_started_issues = debt_issues.select { |issue| not_started_sprint_status?(executive_issue_status_name_at(issue, status_changes, end_date, status_names)) }
    debt_data_quality_report = executive_debt_data_quality_report(debt_issues, end_date)
    debt_data_totals = debt_data_quality_report[:totals]
    open_rows, _open_totals = compute_owner_workload_report
    aged_open_issues = debt_issues.select { |issue| executive_debt_age_days(issue, end_date).to_i >= 30 }
    debt_age_days = debt_issues.filter_map { |issue| executive_debt_age_days(issue, end_date) }
    average_debt_age = debt_age_days.any? ? (debt_age_days.sum.to_f / debt_age_days.size).round(1) : nil
    debt_aging_risk_issues = debt_issues.select do |issue|
      age_days = executive_debt_age_days(issue, end_date)
      next false unless age_days

      age_days > average_debt_age
    end

    {
      period_start: start_date,
      period_end: end_date,
      sprint: sprint,
      sprint_report: sprint_report,
      totals: {
        technical_debt: debt_issues.size,
        beginning_debt: beginning_debt_issues.size,
        new_debt: new_debt_issues.size,
        resolved_debt: resolved_debt_items.size,
        stopped: stopped_issues.size,
        overdue: overdue_issues.size,
        not_started: not_started_issues.size,
        aged_open: aged_open_issues.size,
        missing_required: debt_data_totals[:missing_required].to_i,
        stale_updates: debt_data_totals[:tickets_without_updates].to_i,
        debt_burn_down: resolved_debt_items.size,
        debt_aging_risk: debt_aging_risk_issues.size,
        average_debt_age: average_debt_age
      },
      drilldowns: {
        technical_debt: debt_issues.map(&:id),
        beginning_debt: beginning_debt_issues.map(&:id),
        new_debt: new_debt_issues.map(&:id),
        resolved_debt: resolved_debt_items.map { |item| item[:issue].id },
        stopped: stopped_issues.map(&:id),
        overdue: overdue_issues.map(&:id),
        not_started: not_started_issues.map(&:id),
        aged_open: aged_open_issues.map(&:id),
        missing_required: debt_data_totals[:missing_required_issue_ids] || [],
        stale_updates: debt_data_totals[:tickets_without_updates_issue_ids] || [],
        debt_burn_down: resolved_debt_items.map { |item| item[:issue].id },
        debt_aging_risk: debt_aging_risk_issues.map(&:id)
      },
      debt_by_project_rows: executive_debt_project_rows(debt_issues, end_date, status_changes, status_names),
      debt_by_owner_rows: executive_debt_owner_rows(debt_issues, end_date, status_changes, status_names),
      open_risk_owner_rows: executive_debt_open_risk_owner_rows(open_rows),
      data_quality_rows: debt_data_quality_report[:field_rows] || [],
      debt_issue_rows: executive_debt_issue_rows(debt_issues, end_date, status_changes, status_names),
      completed_debt_rows: executive_completed_debt_rows(resolved_debt_items),
      debt_trend_rows: executive_debt_trend_rows(candidate_issues, status_changes, start_date, end_date, closed_status_ids),
      debt_movement_rows: executive_debt_movement_rows(beginning_debt_issues, new_debt_issues, resolved_debt_items, debt_issues),
      open_age_rows: executive_debt_age_distribution_rows(debt_issues, end_date),
      resolved_age_rows: executive_resolved_debt_age_distribution_rows(resolved_debt_items)
    }
  end

  def executive_technical_debt_candidate_issues
    return [] unless @query&.valid?

    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :tracker, :priority, { custom_values: :custom_field }]
    ).select(&:due_date)
  end

  def executive_debt_data_quality_report(issues, report_date)
    issue_rows = Array(issues).map { |issue| data_quality_issue_row(issue, report_date) }
    totals = data_quality_totals(issue_rows)

    {
      totals: totals,
      field_rows: data_quality_field_rows(totals, issue_rows)
    }
  end

  def executive_debt_open_at(issues, status_changes, snapshot_date, closed_status_ids)
    snapshot_time = snapshot_date.end_of_day
    Array(issues).select do |issue|
      next false if issue.created_on.present? && issue.created_on > snapshot_time
      next false if issue.due_date.blank? || issue.due_date > snapshot_date

      !historically_closed?(issue, status_changes[issue.id], snapshot_time, closed_status_ids)
    end
  end

  def executive_issue_status_name_at(issue, status_changes, snapshot_date, status_names)
    status_id = historical_attribute_value(issue.status_id, status_changes[issue.id], snapshot_date.end_of_day)
    status_names[status_id.to_s] || issue.status&.name || '-'
  end

  def executive_new_debt_issues(issues, status_changes, start_date, end_date, closed_status_ids)
    Array(issues).select do |issue|
      next false if issue.due_date.blank? || !issue.due_date.between?(start_date, end_date)

      !historically_closed?(issue, status_changes[issue.id], issue.due_date.end_of_day, closed_status_ids)
    end
  end

  def executive_resolved_debt_items(issues, closed_status_ids, start_date, end_date)
    closed_at_by_issue = bug_closed_at_by_issue(issues.map(&:id), closed_status_ids, start_date, end_date)

    Array(issues).filter_map do |issue|
      closed_at = closed_at_by_issue[issue.id]
      closed_at ||= issue.closed_on if issue.closed_on.present? && issue.closed_on.to_date.between?(start_date, end_date)
      next if issue.due_date.blank? || closed_at.blank?
      next if issue.due_date > closed_at.to_date

      { issue: issue, closed_at: closed_at }
    end
  end

  def executive_debt_trend_rows(issues, status_changes, start_date, end_date, closed_status_ids)
    flow_snapshot_dates(start_date, end_date).map do |date|
      debt_issues = executive_debt_open_at(issues, status_changes, date, closed_status_ids)
      {
        date: date,
        label: date == date.beginning_of_month ? date.strftime('%b %Y') : format_date(date),
        count: debt_issues.size,
        issue_ids: debt_issues.map(&:id)
      }
    end
  end

  def executive_debt_movement_rows(beginning_debt_issues, new_debt_issues, resolved_debt_items, ending_debt_issues)
    rows = [
      { label: 'Debts at Beginning of Period', count: beginning_debt_issues.size, issue_ids: beginning_debt_issues.map(&:id) },
      { label: 'New Debt During Period', count: new_debt_issues.size, issue_ids: new_debt_issues.map(&:id) },
      { label: 'Resolved Debt During Period', count: resolved_debt_items.size, issue_ids: resolved_debt_items.map { |item| item[:issue].id } },
      { label: 'Debts at End of Period', count: ending_debt_issues.size, issue_ids: ending_debt_issues.map(&:id) }
    ]
    expected_end = beginning_debt_issues.size + new_debt_issues.size - resolved_debt_items.size
    other_net_movement = ending_debt_issues.size - expected_end
    if other_net_movement != 0
      rows.insert(3, { label: 'Reopened / Scope Change', count: other_net_movement, issue_ids: [] })
    end
    rows
  end

  def executive_debt_age_distribution_rows(issues, snapshot_date)
    executive_age_distribution_rows(Array(issues).filter_map { |issue| executive_debt_age_days(issue, snapshot_date) })
  end

  def executive_resolved_debt_age_distribution_rows(items)
    executive_age_distribution_rows(Array(items).filter_map { |item| executive_resolved_debt_age_days(item) })
  end

  def executive_age_distribution_rows(age_days)
    buckets = [
      { label: '0-7d', min: 0, max: 7 },
      { label: '8-14d', min: 8, max: 14 },
      { label: '15-30d', min: 15, max: 30 },
      { label: '31-60d', min: 31, max: 60 },
      { label: '60d+', min: 61, max: nil }
    ]

    buckets.map do |bucket|
      count = age_days.count do |age|
        age >= bucket[:min] && (bucket[:max].nil? || age <= bucket[:max])
      end
      bucket.merge(count: count)
    end
  end

  def executive_debt_age_days(issue, snapshot_date)
    return unless TicketJourneyPerformance.aging_eligible?(issue.status&.name)
    return if issue.due_date.blank?

    [(snapshot_date - issue.due_date).to_i, 0].max
  end

  def executive_resolved_debt_age_days(item)
    issue = item[:issue]
    return unless TicketJourneyPerformance.aging_eligible?(issue.status&.name)
    return if issue.due_date.blank? || item[:closed_at].blank?

    [(item[:closed_at].to_date - issue.due_date).to_i, 0].max
  end

  def executive_debt_project_rows(debt_issues, snapshot_date = User.current.today, status_changes = {}, status_names = nil)
    status_names ||= IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)
    Array(debt_issues).group_by(&:project)
                      .map do |project, issues|
      {
        project: project&.name || '-',
        count: issues.size,
        stopped: issues.count { |issue| paused_status?(executive_issue_status_name_at(issue, status_changes, snapshot_date, status_names)) },
        overdue: issues.size,
        oldest_age: executive_oldest_debt_age(issues, snapshot_date),
        issue_ids: issues.map(&:id)
      }
    end.sort_by { |row| [-row[:count].to_i, -row[:stopped].to_i, -row[:overdue].to_i, row[:project].to_s.downcase] }
  end

  def executive_debt_owner_rows(debt_issues, snapshot_date = User.current.today, status_changes = {}, status_names = nil)
    status_names ||= IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)
    Array(debt_issues).group_by { |issue| ticket_owner_info(issue) }
                      .map do |(_owner_value, owner_name), issues|
      {
        owner: owner_name,
        count: issues.size,
        stopped: issues.count { |issue| paused_status?(executive_issue_status_name_at(issue, status_changes, snapshot_date, status_names)) },
        overdue: issues.size,
        oldest_age: executive_oldest_debt_age(issues, snapshot_date),
        issue_ids: issues.map(&:id)
      }
    end.sort_by { |row| [-row[:count].to_i, -row[:stopped].to_i, -row[:overdue].to_i, row[:owner].to_s.downcase] }
  end

  def executive_debt_open_risk_owner_rows(open_rows)
    Array(open_rows).map do |row|
      attention = row[:stopped].to_i + row[:overdue].to_i + row[:priority_open].to_i
      row.merge(attention: attention)
    end.select { |row| row[:attention].positive? || row[:oldest_age].to_i >= 30 }
       .sort_by { |row| [-row[:attention].to_i, -row[:oldest_age].to_i, -row[:total_open].to_i, row[:owner].to_s.downcase] }
       .first(10)
  end

  def executive_debt_issue_rows(debt_issues, snapshot_date = User.current.today, status_changes = {}, status_names = nil)
    status_names ||= IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)
    Array(debt_issues).map do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      status_at_end = executive_issue_status_name_at(issue, status_changes, snapshot_date, status_names)
      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        project: issue.project&.name || '-',
        owner: owner_name,
        owner_value: owner_value,
        tracker: issue.tracker&.name || '-',
        status: status_at_end,
        current_status: issue.status&.name || '-',
        priority: issue.priority&.name || '-',
        due_date: issue.due_date,
        original_sprint: issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence || '-',
        age_days: executive_debt_age_days(issue, snapshot_date),
        updated_on: issue.updated_on,
        stopped: paused_status?(status_at_end),
        overdue: true
      }
    end.sort_by { |row| [row[:stopped] ? 0 : 1, row[:overdue] ? 0 : 1, -row[:age_days].to_i, row[:issue_id].to_i] }
  end

  def executive_completed_debt_rows(items)
    Array(items).map do |item|
      issue = item[:issue]
      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        project: issue.project&.name || '-',
        owner: ticket_owner_info(issue).last,
        tracker: issue.tracker&.name || '-',
        status: issue.status&.name || '-',
        due_date: issue.due_date,
        closed_at: item[:closed_at],
        original_sprint: issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence || '-',
        debt_age_days: executive_resolved_debt_age_days(item)
      }
    end.sort_by { |row| [-row[:debt_age_days].to_i, row[:project].to_s.downcase, row[:issue_id].to_i] }
  end

  def executive_oldest_debt_age(issues, snapshot_date)
    Array(issues).filter_map { |issue| executive_debt_age_days(issue, snapshot_date) }.max
  end

  # ---------------------------------------------------------------
  # SPRINT DELIVERY helpers
  # ---------------------------------------------------------------
  def sprint_delivery_sprints
    sprint_tracker_ids = Tracker.where(name: ['Sprint']).pluck(:id)
    return [] if sprint_tracker_ids.empty?

    Issue.visible(User.current).includes(:status, :tracker)
         .where(project_id: project_and_subproject_ids, tracker_id: sprint_tracker_ids)
         .order(Arel.sql("#{Issue.table_name}.id DESC"))
         .limit(50)
         .to_a
  end

  def sprint_delivery_query_params
    query_params = params.to_unsafe_h.deep_dup.deep_stringify_keys
    operators = (query_params['op'] || {}).deep_stringify_keys

    remove_query_param_filter(query_params, 'status_id') if operators['status_id'] == 'o'
    query_params
  end

  def all_status_query_params
    query_params = params.to_unsafe_h.deep_dup.deep_stringify_keys
    operators = (query_params['op'] || {}).deep_stringify_keys

    remove_query_param_filter(query_params, 'status_id') if operators['status_id'] == 'o'
    query_params
  end

  def executive_team_performance_query_params
    query_params = default_excluded_status_query_params(['New', 'Archived', 'Ongoing'], base_params: all_status_query_params)
    default_tracker_query_params(technical_tracker_ids, base_params: query_params)
  end

  def executive_overview_query_params
    default_tracker_query_params(technical_tracker_ids, base_params: all_status_query_params)
  end

  def executive_technical_debt_query_params
    default_tracker_query_params(technical_tracker_ids, base_params: all_status_query_params)
  end

  def flow_report_query_params
    query_params = params.to_unsafe_h.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    filters = Array(query_params['f']).map(&:to_s)
    return query_params if filters.include?('status_id')

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['status_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['status_id'] = '*'
    query_params['v']['status_id'] = ['']
    query_params
  end

  def data_quality_query_params
    query_params = default_excluded_status_query_params(
      ['New', 'Done', 'Done / Closed', 'Ongoing', 'Archived']
    )
    default_tracker_query_params(technical_tracker_ids, base_params: query_params)
  end

  def owner_performance_query_params
    query_params = default_included_status_query_params_except(
      OWNER_PERFORMANCE_EXCLUDED_STATUS_NAMES,
      base_params: params.to_unsafe_h
    )
    default_tracker_query_params(owner_performance_tracker_ids, base_params: query_params)
  end

  def owner_performance_tracker_ids
    @owner_performance_tracker_ids ||= Tracker.where(name: OWNER_PERFORMANCE_TRACKER_NAMES).pluck(:id)
  end

  def default_included_status_query_params_except(excluded_status_names, base_params: params.to_unsafe_h)
    query_params = base_params.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    filters = Array(query_params['f']).map(&:to_s)
    return query_params if filters.include?('status_id')

    status_ids = IssueStatus.where.not(name: excluded_status_names).pluck(:id).map(&:to_s)
    return query_params if status_ids.empty?

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['status_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['status_id'] = '='
    query_params['v']['status_id'] = status_ids
    query_params
  end

  def default_excluded_status_query_params(status_names, base_params: params.to_unsafe_h)
    query_params = base_params.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    filters = Array(query_params['f']).map(&:to_s)
    return query_params if filters.include?('status_id')

    status_ids = IssueStatus.where(name: status_names).pluck(:id).map(&:to_s)
    return query_params if status_ids.empty?

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['status_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['status_id'] = '!'
    query_params['v']['status_id'] = status_ids
    query_params
  end

  def default_tracker_query_params(tracker_ids, base_params: params.to_unsafe_h)
    query_params = base_params.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    filters = Array(query_params['f']).map(&:to_s)
    return query_params if filters.include?('tracker_id')

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['tracker_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['tracker_id'] = '='
    query_params['v']['tracker_id'] = Array(tracker_ids).map(&:to_s).presence || ['0']
    query_params
  end

  def bug_tracker_query_params(base_params: params.to_unsafe_h)
    query_params = base_params.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    remove_query_param_filter(query_params, 'tracker_id')
    filters = Array(query_params['f']).map(&:to_s).reject(&:blank?)

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['tracker_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['tracker_id'] = '='
    query_params['v']['tracker_id'] = bug_tracker_ids.map(&:to_s).presence || ['0']
    query_params
  end

  def default_closed_status_query_params(base_params: params.to_unsafe_h)
    query_params = base_params.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    filters = Array(query_params['f']).map(&:to_s)
    return query_params if filters.include?('status_id')

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['status_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['status_id'] = 'c'
    query_params['v']['status_id'] = ['']
    query_params
  end

  def bug_tracker_ids
    @bug_tracker_ids ||= Tracker.where(name: 'Bug').pluck(:id)
  end

  def technical_tracker_ids
    @technical_tracker_ids ||= Tracker.where(name: TRACKER_FAMILY_DEFINITIONS[:internal][:tracker_names]).pluck(:id)
  end

  def remove_query_param_filter(query_params, field_name)
    filters = Array(query_params['f']).map(&:to_s)
    query_params['f'] = filters.reject { |filter| filter == field_name }
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op'].delete(field_name)
    query_params['v'].delete(field_name)
  end

  def selected_sprint(sprints)
    requested_id = params[:sprint_id].presence
    return sprints.find { |sprint| sprint.id == requested_id.to_i } if requested_id.present?

    sprints.find { |sprint| !sprint.status&.is_closed? } || sprints.first
  end

  def compute_sprint_delivery_report(sprint)
    empty_report = empty_sprint_delivery_report(sprint)
    return empty_report if sprint.nil? || !@query&.valid?

    issues = sprint_related_issues(sprint)
    issues = apply_sprint_delivery_query_filters(issues) if sprint_delivery_query_filter_active?
    issues = issues.reject { |issue| issue.id == sprint.id || issue.tracker&.name.to_s == 'Sprint' }
                   .sort_by { |issue| [issue.due_date || Date.new(9999, 12, 31), issue.start_date || Date.new(9999, 12, 31), issue.id] }

    totals = sprint_delivery_totals(sprint, issues)
    status_rows = sprint_delivery_status_rows(issues)
    status_owner_matrix = sprint_delivery_status_owner_matrix(issues)
    duration_items = sprint_delivery_duration_items(issues)
    owner_rows = sprint_delivery_owner_rows(sprint, issues)
    issue_rows = sprint_delivery_issue_rows(sprint, issues)

    trend_data = sprint_delivery_trend_data(sprint, issues)

    empty_report.merge(
      issues: issues,
      issue_rows: issue_rows,
      totals: totals,
      status_rows: status_rows,
      status_owner_matrix: status_owner_matrix,
      time_efficiency_rows: sprint_delivery_time_efficiency_rows(duration_items.values),
      priority_delivery_rows: sprint_delivery_priority_delivery_rows(issues, duration_items),
      owner_rows: owner_rows,
      health: sprint_delivery_health(totals),
      trend_status_rows: trend_data[:status_rows],
      trend_tracker_rows: trend_data[:tracker_rows],
      trend_dates: trend_data[:dates],
      trend_summary: trend_data[:summary]
    )
  end

  def safe_compute_sprint_delivery_report(sprint, context: 'Sprint Delivery')
    compute_sprint_delivery_report(sprint)
  rescue StandardError => e
    Rails.logger.warn("[TicketJourney] #{context} sprint summary skipped: #{e.class} - #{e.message}")
    empty_sprint_delivery_report(sprint)
  end

  def compute_planning_estimation_report(sprint)
    empty_report = empty_planning_estimation_report(sprint)
    return empty_report if sprint.nil? || !@query&.valid?

    delivery_report = compute_sprint_delivery_report(sprint)
    issues = delivery_report[:issues]
    totals = delivery_report[:totals]
    issue_ids = issues.map(&:id)
    estimated_hours = issues.sum { |issue| issue.estimated_hours.to_f }
    owner_estimated_hours = issues.sum { |issue| ticket_owner_estimation_hours(issue) }
    spent_hours_by_issue_id = planning_time_entry_hours_by_issue(issue_ids, sprint.start_date, sprint.due_date)
    spent_hours = spent_hours_by_issue_id.values.sum
    total_complexity_weight = issues.sum { |issue| complexity_weight(issue) }
    average_complexity_weight = issues.any? ? total_complexity_weight / issues.size : 0.0
    deviation_hours = spent_hours - estimated_hours
    deviation_rate = estimated_hours.positive? ? deviation_hours / estimated_hours : 0.0
    estimation_accuracy = estimated_hours.positive? ? [1.0 - (deviation_hours.abs / estimated_hours), 0.0].max : 0.0
    owner_deviation_hours = spent_hours - owner_estimated_hours
    owner_deviation_rate = owner_estimated_hours.positive? ? owner_deviation_hours / owner_estimated_hours : 0.0
    owner_estimation_accuracy = owner_estimated_hours.positive? ? [1.0 - (owner_deviation_hours.abs / owner_estimated_hours), 0.0].max : 0.0
    pm_owner_variance_hours = owner_estimated_hours - estimated_hours
    pm_owner_variance_rate = estimated_hours.positive? ? pm_owner_variance_hours / estimated_hours : 0.0
    current_scope = issues.reject { |issue| carry_over_sprint_issue?(sprint, issue) }
    carry_over = issues.select { |issue| carry_over_sprint_issue?(sprint, issue) }
    not_started = issues.select { |issue| not_started_sprint_status?(issue.status&.name) }
    missing_estimation = issues.select { |issue| issue.estimated_hours.blank? || issue.estimated_hours.to_f <= 0 }
    missing_owner_estimation = issues.select { |issue| ticket_owner_estimation_hours(issue) <= 0 }
    missing_complexity = issues.select { |issue| complexity_weight(issue) <= 0 }
    feature_impact_issues = planning_feature_impact_issues(issues)

    empty_report.merge(
      issues: issues,
      totals: totals.merge(
        estimated_hours: estimated_hours,
        owner_estimated_hours: owner_estimated_hours,
        spent_hours: spent_hours,
        deviation_hours: deviation_hours,
        deviation_rate: deviation_rate,
        estimation_accuracy: estimation_accuracy,
        owner_deviation_hours: owner_deviation_hours,
        owner_deviation_rate: owner_deviation_rate,
        owner_estimation_accuracy: owner_estimation_accuracy,
        pm_owner_variance_hours: pm_owner_variance_hours,
        pm_owner_variance_rate: pm_owner_variance_rate,
        missing_estimation: missing_estimation.size,
        missing_owner_estimation: missing_owner_estimation.size,
        total_complexity_weight: total_complexity_weight,
        average_complexity_weight: average_complexity_weight,
        missing_complexity: missing_complexity.size
      ),
      planning_vs_actual_rows: planning_vs_actual_rows(issues, estimated_hours, owner_estimated_hours, spent_hours, deviation_hours, deviation_rate, owner_deviation_hours, owner_deviation_rate, pm_owner_variance_hours, pm_owner_variance_rate),
      composition_rows: planning_composition_rows(sprint, issues, current_scope, carry_over),
      planned_health_rows: planning_field_health_rows(issues),
      complexity_rows: planning_complexity_owner_rows(issues, spent_hours_by_issue_id),
      feature_impact_rows: planning_feature_impact_rows(feature_impact_issues, spent_hours_by_issue_id),
      feature_impact_totals: planning_feature_impact_totals(feature_impact_issues, spent_hours_by_issue_id),
      not_started_rows: planning_not_started_rows(sprint, not_started),
      reliability_rows: planning_reliability_rows(sprint, totals),
      drilldowns: {
        committed: issue_ids,
        completed: issues.select { |issue| completed_sprint_status?(issue.status&.name) }.map(&:id),
        not_delivered: issues.reject { |issue| completed_sprint_status?(issue.status&.name) }.map(&:id),
        carry_over: carry_over.map(&:id),
        current_scope: current_scope.map(&:id),
        not_started: not_started.map(&:id),
        missing_estimation: missing_estimation.map(&:id),
        missing_owner_estimation: missing_owner_estimation.map(&:id),
        missing_complexity: missing_complexity.map(&:id),
        technical_debt: issues.select { |issue| carry_over_sprint_issue?(sprint, issue) && !completed_sprint_status?(issue.status&.name) }.map(&:id)
      }
    )
  end

  def empty_planning_estimation_report(sprint)
    {
      sprint: sprint,
      issues: [],
      totals: empty_sprint_delivery_report(sprint)[:totals].merge(
        estimated_hours: 0.0,
        owner_estimated_hours: 0.0,
        spent_hours: 0.0,
        deviation_hours: 0.0,
        deviation_rate: 0.0,
        estimation_accuracy: 0.0,
        owner_deviation_hours: 0.0,
        owner_deviation_rate: 0.0,
        owner_estimation_accuracy: 0.0,
        pm_owner_variance_hours: 0.0,
        pm_owner_variance_rate: 0.0,
        missing_estimation: 0,
        missing_owner_estimation: 0,
        total_complexity_weight: 0.0,
        average_complexity_weight: 0.0,
        missing_complexity: 0
      ),
      planning_vs_actual_rows: [],
      composition_rows: [],
      planned_health_rows: [],
      complexity_rows: [],
      feature_impact_rows: [],
      feature_impact_totals: {
        issue_ids: [],
        tickets: 0,
        complexity_weight: 0.0,
        pm_estimate_hours: 0.0,
        owner_estimate_hours: 0.0,
        spent_hours: 0.0
      },
      not_started_rows: [],
      reliability_rows: [],
      drilldowns: {
        committed: [],
        completed: [],
        not_delivered: [],
        carry_over: [],
        current_scope: [],
        not_started: [],
        missing_estimation: [],
        missing_owner_estimation: [],
        missing_complexity: [],
        technical_debt: []
      }
    }
  end

  def planning_time_entry_hours(issue_ids, start_date, end_date)
    planning_time_entry_hours_by_issue(issue_ids, start_date, end_date).values.sum
  end

  def planning_time_entry_hours_by_issue(issue_ids, start_date, end_date)
    return {} if issue_ids.empty?

    scope = TimeEntry.where(issue_id: issue_ids)
    scope = scope.where("#{TimeEntry.table_name}.spent_on >= ?", start_date) if start_date.present?
    scope = scope.where("#{TimeEntry.table_name}.spent_on <= ?", end_date) if end_date.present?
    scope.group(:issue_id).sum(:hours).transform_values(&:to_f)
  end

  def planning_vs_actual_rows(issues, estimated_hours, owner_estimated_hours, spent_hours, deviation_hours, deviation_rate, owner_deviation_hours, owner_deviation_rate, pm_owner_variance_hours, pm_owner_variance_rate)
    [
      { item: 'Sprint Tickets #', value: issues.size, percent: 1.0, note: 'Total committed sprint tickets' },
      { item: 'Total PM Estimation (h)', value: estimated_hours, percent: nil, note: 'Sum of Redmine estimated time on committed tickets', hours: true },
      { item: 'Total Owner Estimation (h)', value: owner_estimated_hours, percent: nil, note: 'Sum of Ticket Owner Estimation custom field on committed tickets', hours: true },
      { item: 'Total Spent Time During Sprint Period (h)', value: spent_hours, percent: nil, note: 'Time entries during sprint start/due period', hours: true },
      { item: 'PM vs Owner Estimation Variance (h)', value: pm_owner_variance_hours, percent: nil, note: 'Owner estimation minus PM estimation', hours: true, signed: true },
      { item: 'PM vs Owner Estimation Variance (%)', value: pm_owner_variance_rate, percent: pm_owner_variance_rate, note: 'Owner estimation variance divided by PM estimation', percentage_value: true },
      { item: 'Spent vs PM Estimation Deviation (h)', value: deviation_hours, percent: nil, note: 'Spent time minus PM estimated time', hours: true, signed: true },
      { item: 'Spent vs PM Estimation Deviation (%)', value: deviation_rate, percent: deviation_rate, note: 'Deviation divided by PM estimated time', percentage_value: true },
      { item: 'Spent vs Owner Estimation Deviation (h)', value: owner_deviation_hours, percent: nil, note: 'Spent time minus owner estimated time', hours: true, signed: true },
      { item: 'Spent vs Owner Estimation Deviation (%)', value: owner_deviation_rate, percent: owner_deviation_rate, note: 'Deviation divided by owner estimated time', percentage_value: true }
    ]
  end

  def planning_composition_rows(sprint, issues, current_scope, carry_over)
    total = issues.size
    [
      {
        item: 'Current Scope',
        count: current_scope.size,
        percent: ratio(current_scope.size, total),
        issue_ids: current_scope.map(&:id),
        note: 'Tickets not classified as carry-over; missing due dates remain unclassified'
      },
      {
        item: 'Carry-over by Due Date',
        count: carry_over.size,
        percent: ratio(carry_over.size, total),
        issue_ids: carry_over.map(&:id),
        note: 'Tickets whose current due date is before the selected sprint start date'
      },
      {
        item: 'Total Sprint Planned Tickets',
        count: total,
        percent: 1.0,
        issue_ids: issues.map(&:id),
        note: 'Total committed sprint tickets'
      }
    ]
  end

  def planning_field_health_rows(issues)
    total = issues.size
    checks = [
      ['Without Owner', issues.select { |issue| ticket_owner_info(issue).first.blank? }],
      ['Without Start Date', issues.select { |issue| issue.start_date.blank? }],
      ['Without Due Date', issues.select { |issue| issue.due_date.blank? }],
      ['Without PM Estimation', issues.select { |issue| issue.estimated_hours.blank? || issue.estimated_hours.to_f <= 0 }],
      ['Without Owner Estimation', issues.select { |issue| ticket_owner_estimation_hours(issue) <= 0 }],
      ['Without Complexity Weight', issues.select { |issue| complexity_weight(issue) <= 0 }]
    ]

    checks.map do |label, matching_issues|
      {
        label: label,
        count: matching_issues.size,
        percent: ratio(matching_issues.size, total),
        issue_ids: matching_issues.map(&:id)
      }
    end
  end

  def planning_not_started_rows(sprint, issues)
    issues.sort_by { |issue| [issue.due_date || Date.new(9999, 12, 31), issue.id] }.map do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      {
        issue: issue,
        owner_value: owner_value,
        owner: owner_name.presence || 'No Ticket Owner',
        priority: issue.priority&.name.presence || '-',
        original_sprint: issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence || '-',
        owner_estimation_hours: ticket_owner_estimation_hours(issue),
        risk: planning_not_started_risk(sprint, issue)
      }
    end
  end

  def planning_not_started_risk(sprint, issue)
    return 'Overdue' if sprint_delivery_overdue?(issue)
    return 'Carry-over' if carry_over_sprint_issue?(sprint, issue)
    return 'Missing Due Date' if issue.due_date.blank?

    'Watch'
  end

  def planning_reliability_rows(sprint, totals)
    [
      {
        sprint: sprint,
        planned: totals[:committed],
        committed: totals[:committed],
        done_committed: totals[:completed],
        reliability: totals[:completion_rate],
        carry_over: totals[:carry_over_rate],
        not_started: ratio(totals[:not_started], totals[:committed])
      }
    ]
  end

  def empty_sprint_delivery_report(sprint)
    {
      sprint: sprint,
      issues: [],
      totals: {
        committed: 0,
        completed: 0,
        not_delivered: 0,
        completion_rate: 0.0,
        carry_over: 0,
        carry_over_rate: 0.0,
        current_scope: 0,
        stopped: 0,
        blocked: 0,
        blocked_duration_days: 0,
        throughput: 0.0,
        not_started: 0,
        returned: 0,
        overdue: 0,
        technical_debt: 0
      },
      issue_rows: [],
      status_rows: [],
      status_owner_matrix: { owners: [], rows: [], group_rows: [], total: 0 },
      time_efficiency_rows: [],
      priority_delivery_rows: [],
      owner_rows: [],
      health: { label: 'No Sprint', tone: :dim, note: 'No Sprint tracker issue was found for this project.' },
      trend_status_rows: [],
      trend_tracker_rows: [],
      trend_dates: [],
      trend_summary: {}
    }
  end

  def sprint_related_issues(sprint)
    relations = IssueRelation.where(issue_from_id: sprint.id)
                             .or(IssueRelation.where(issue_to_id: sprint.id))

    related_ids = relations.flat_map do |relation|
      [relation.issue_from_id, relation.issue_to_id]
    end.uniq - [sprint.id]

    return [] if related_ids.empty?

    Issue.visible(User.current).includes(:status, :tracker, :priority, :assigned_to, :fixed_version, { custom_values: :custom_field })
         .where(id: related_ids, project_id: project_and_subproject_ids)
         .to_a
  end

  def sprint_delivery_query_filter_active?
    query_params = sprint_delivery_query_params
    return true if query_params['query_id'].present?
    return true if @query&.filters&.key?('tracker_id')

    Array(query_params['f']).map(&:to_s).reject(&:blank?).any?
  end

  def apply_sprint_delivery_query_filters(issues)
    return issues unless @query&.valid?

    filtered_ids = dashboard_query_issues(include: []).map(&:id)
    issues.select { |issue| filtered_ids.include?(issue.id) }
  end

  def sprint_delivery_totals(sprint, issues)
    committed = issues.size
    completed = issues.count { |issue| completed_sprint_status?(issue.status&.name) }
    stopped = issues.count { |issue| paused_status?(issue.status&.name) }
    blocked = stopped
    not_started = issues.count { |issue| not_started_sprint_status?(issue.status&.name) }
    returned = issues.count { |issue| status_role(issue.status&.name) == :returned }
    overdue = issues.count { |issue| sprint_delivery_overdue?(issue) }
    carry_over = issues.count { |issue| carry_over_sprint_issue?(sprint, issue) }
    technical_debt = issues.count { |issue| carry_over_sprint_issue?(sprint, issue) && !completed_sprint_status?(issue.status&.name) }

    sprint_duration_weeks = sprint_duration_in_weeks(sprint)
    throughput = sprint_duration_weeks.positive? ? (completed.to_f / sprint_duration_weeks).round(1) : completed.to_f

    blocked_duration_days = sprint_blocked_duration_days(issues, sprint)

    {
      committed: committed,
      completed: completed,
      not_delivered: committed - completed,
      completion_rate: ratio(completed, committed),
      carry_over: carry_over,
      carry_over_rate: ratio(carry_over, committed),
      current_scope: committed - carry_over,
      stopped: stopped,
      blocked: blocked,
      blocked_duration_days: blocked_duration_days,
      throughput: throughput,
      not_started: not_started,
      returned: returned,
      overdue: overdue,
      technical_debt: technical_debt
    }
  end

  def sprint_delivery_status_rows(issues)
    status_counts = issues.group_by { |issue| sprint_delivery_matrix_status_label(issue.status&.name) }
                          .transform_values(&:size)
    total = issues.size

    FLOW_STATUS_ORDER.map do |status_name|
      count = status_counts.delete(status_name).to_i
      {
        status: status_name,
        group: sprint_delivery_status_group(status_name),
        count: count,
        percent: ratio(count, total),
        separator_before: FLOW_STATUS_SEPARATOR_BEFORE.include?(status_name)
      }
    end.select { |row| row[:count].positive? || sprint_delivery_core_status?(row[:status]) } +
      status_counts.sort_by { |status_name, _count| status_name.downcase }.map do |status_name, count|
        {
          status: status_name,
          group: 'Other',
          count: count,
          percent: ratio(count, total),
          separator_before: false
        }
      end
  end

  def sprint_delivery_status_owner_matrix(issues)
    total = issues.size
    owners = sprint_delivery_matrix_owners(issues)
    rows = sprint_delivery_matrix_status_rows(issues, owners, total)

    {
      owners: owners,
      rows: rows,
      group_rows: sprint_delivery_matrix_group_rows(rows, owners, total),
      total: total
    }
  end

  def sprint_delivery_matrix_owners(issues)
    issues.group_by { |issue| ticket_owner_info(issue) }
          .map do |(owner_value, owner_name), owner_issues|
      {
        key: sprint_delivery_owner_key(owner_value),
        value: owner_value,
        name: owner_name.presence || 'No Ticket Owner',
        count: owner_issues.size,
        issue_ids: owner_issues.map(&:id)
      }
    end
          .sort_by { |owner| [-owner[:count], owner[:name].to_s.downcase] }
  end

  def sprint_delivery_matrix_status_rows(issues, owners, total)
    issues_by_status = issues.group_by { |issue| sprint_delivery_matrix_status_label(issue.status&.name) }

    rows = FLOW_STATUS_ORDER.map do |status_name|
      status_issues = issues_by_status.delete(status_name) || []
      sprint_delivery_matrix_status_row(status_name, status_issues, owners, total)
    end.select { |row| row[:total].positive? || sprint_delivery_core_status?(row[:status]) }

    extra_rows = issues_by_status.sort_by { |status_name, _status_issues| status_name.to_s.downcase }
                                 .map do |status_name, status_issues|
      sprint_delivery_matrix_status_row(status_name, status_issues, owners, total, group: 'Other')
    end

    rows + extra_rows
  end

  def sprint_delivery_matrix_status_row(status_name, status_issues, owners, total, group: nil)
    issues_by_owner = status_issues.group_by { |issue| sprint_delivery_owner_key(ticket_owner_info(issue).first) }
    issue_ids = status_issues.map(&:id)

    {
      status: status_name,
      group: group || sprint_delivery_status_group(status_name),
      total: status_issues.size,
      percent: ratio(status_issues.size, total),
      issue_ids: issue_ids,
      separator_before: FLOW_STATUS_SEPARATOR_BEFORE.include?(status_name),
      cells: owners.map do |owner|
        owner_issues = issues_by_owner[owner[:key]] || []
        {
          owner_key: owner[:key],
          owner_value: owner[:value],
          count: owner_issues.size,
          issue_ids: owner_issues.map(&:id)
        }
      end
    }
  end

  def sprint_delivery_matrix_group_rows(rows, owners, total)
    %w[WIP Stopped Done].filter_map do |group_name|
      group_rows = rows.select { |row| row[:group] == group_name }
      group_issue_ids = group_rows.flat_map { |row| row[:issue_ids] }.uniq
      next if group_issue_ids.empty?

      {
        status: "#{group_name} Total",
        group: group_name,
        total: group_issue_ids.size,
        percent: ratio(group_issue_ids.size, total),
        issue_ids: group_issue_ids,
        cells: owners.map do |owner|
          owner_issue_ids = group_rows.flat_map do |row|
            row[:cells].find { |cell| cell[:owner_key] == owner[:key] }&.fetch(:issue_ids, [])
          end.uniq
          {
            owner_key: owner[:key],
            owner_value: owner[:value],
            count: owner_issue_ids.size,
            issue_ids: owner_issue_ids
          }
        end
      }
    end
  end

  def sprint_delivery_matrix_status_label(status_name)
    role = status_role(status_name)

    case role
    when :done
      'Done / Closed'
    when :archived
      'Archived'
    else
      FLOW_STATUS_ORDER.find { |label| status_role(label) == role } ||
        status_name.to_s.presence ||
        'No Status'
    end
  end

  def sprint_delivery_owner_key(owner_value)
    owner_value.present? ? owner_value.to_s : '__no_ticket_owner__'
  end

  def sprint_delivery_duration_items(issues)
    return {} if issues.empty?

    transitions_by_issue = load_transitions(issues)
    issues.each_with_object({}) do |issue, items|
      family_key = tracker_family_for_issue(issue)
      transitions = transitions_by_issue[issue.id] || []
      items[issue.id] = {
        issue: issue,
        family_key: family_key,
        durations: calculate_durations_for_family(family_key, transitions)
      }
    end
  end

  def sprint_delivery_time_efficiency_rows(items)
    completed_items = items.select { |item| completed_sprint_status?(item[:issue].status&.name) }
    cycle_items = completed_items.filter_map do |item|
      hours = completed_cycle_time_hours(item)
      next if hours.blank?

      { issue_id: item[:issue].id, hours: hours }
    end
    lead_items = completed_items.filter_map do |item|
      issue = item[:issue]
      terminal_time = terminal_time_for_periods(item[:durations][:periods] || [])
      next if terminal_time.blank? || issue.created_on.blank? || terminal_time <= issue.created_on

      { issue_id: issue.id, hours: (terminal_time - issue.created_on) / 3600.0 }
    end

    [
      {
        metric: 'Average Cycle Time',
        value_hours: average_sprint_delivery_hours(cycle_items),
        count: cycle_items.size,
        issue_ids: cycle_items.map { |entry| entry[:issue_id] },
        note: 'Close/archive time minus first In Progress time, excluding paused time.'
      },
      {
        metric: 'Average Lead Time',
        value_hours: average_sprint_delivery_hours(lead_items),
        count: lead_items.size,
        issue_ids: lead_items.map { |entry| entry[:issue_id] },
        note: 'Close/archive time minus ticket creation time.'
      }
    ]
  end

  def sprint_delivery_priority_delivery_rows(issues, duration_items)
    priority_issues = issues.select { |issue| priority_performance_ticket?(issue) }
    completed_on_time = priority_issues.select { |issue| sprint_delivery_completed_on_time?(issue, duration_items[issue.id]) }
    completed_priority_items = priority_issues.filter_map do |issue|
      item = duration_items[issue.id]
      hours = completed_cycle_time_hours(item) if item
      next if hours.blank?

      { issue_id: issue.id, hours: hours }
    end
    delayed_issues = priority_issues - completed_on_time

    [
      {
        priority_group: 'Urgent / Immediate',
        total: priority_issues.size,
        issue_ids: priority_issues.map(&:id),
        completed_on_time: completed_on_time.size,
        completed_on_time_issue_ids: completed_on_time.map(&:id),
        delivery_rate: ratio(completed_on_time.size, priority_issues.size),
        avg_cycle_hours: average_sprint_delivery_hours(completed_priority_items),
        avg_cycle_issue_ids: completed_priority_items.map { |entry| entry[:issue_id] },
        delayed: delayed_issues.size,
        delayed_issue_ids: delayed_issues.map(&:id)
      }
    ]
  end

  def sprint_delivery_completed_on_time?(issue, item)
    return false if item.blank? || issue.due_date.blank?
    return false unless completed_sprint_status?(issue.status&.name)

    terminal_time = terminal_time_for_periods(item[:durations][:periods] || [])
    terminal_time.present? && terminal_time <= issue.due_date.end_of_day
  end

  def average_sprint_delivery_hours(entries)
    hours = entries.map { |entry| entry[:hours].to_f }.select(&:positive?)
    return if hours.empty?

    hours.sum / hours.size
  end

  def sprint_delivery_owner_rows(sprint, issues)
    total = issues.size
    rows = issues.group_by { |issue| ticket_owner_info(issue) }
                 .map do |(owner_value, owner_name), owner_issues|
      completed = owner_issues.count { |issue| completed_sprint_status?(issue.status&.name) }
      {
        owner_value: owner_value,
        owner: owner_name.presence || 'No Ticket Owner',
        committed: owner_issues.size,
        completed: completed,
        completion_rate: ratio(completed, owner_issues.size),
        not_started: owner_issues.count { |issue| not_started_sprint_status?(issue.status&.name) },
        stopped: owner_issues.count { |issue| paused_status?(issue.status&.name) },
        returned: owner_issues.count { |issue| status_role(issue.status&.name) == :returned },
        overdue: owner_issues.count { |issue| sprint_delivery_overdue?(issue) },
        carry_over: owner_issues.count { |issue| carry_over_sprint_issue?(sprint, issue) },
        share: ratio(owner_issues.size, total)
      }
    end

    rows.sort_by { |row| [-row[:committed], -row[:stopped], -row[:overdue], row[:owner].to_s.downcase] }
  end

  def sprint_delivery_issue_rows(sprint, issues)
    issues.map do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      flags = []
      flags << 'Carry-over' if carry_over_sprint_issue?(sprint, issue)
      flags << 'Stopped' if paused_status?(issue.status&.name)
      flags << 'Overdue' if sprint_delivery_overdue?(issue)
      flags << 'Not Started' if not_started_sprint_status?(issue.status&.name)
      flags << 'Returned' if status_role(issue.status&.name) == :returned

      {
        issue: issue,
        owner_value: owner_value,
        owner: owner_name.presence || 'Unassigned',
        original_sprint: issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence || '-',
        flags: flags
      }
    end
  end

  def sprint_delivery_health(totals)
    if totals[:committed].to_i.zero?
      { label: 'No Scope', tone: :dim, note: 'The selected sprint has no related committed tickets.' }
    elsif totals[:stopped].to_i.positive? || totals[:overdue].to_i.positive?
      { label: 'Risk', tone: :red, note: 'Stopped or overdue sprint work needs PM/team follow-up.' }
    elsif totals[:carry_over].to_i.positive? || totals[:not_started].to_i.positive? || totals[:returned].to_i.positive?
      { label: 'Watch', tone: :orange, note: 'Sprint scope has carry-over, not-started, or returned work to monitor.' }
    else
      { label: 'Good', tone: :green, note: 'No stopped, overdue, returned, or carry-over signals were found.' }
    end
  end

  def sprint_delivery_trend_data(sprint, issues)
    return { status_rows: [], tracker_rows: [], dates: [], summary: {} } if issues.empty? || sprint.nil?

    today = User.current.today || Date.today
    anchor_date = sprint.created_on&.to_date || sprint.due_date || today
    start_date = sprint.start_date || (anchor_date - 13.days)
    end_date = [sprint.due_date || today, today].compact.min
    end_date = start_date if end_date.blank? || end_date < start_date

    dates = flow_snapshot_dates(start_date, end_date)
    return { status_rows: [], tracker_rows: [], dates: [], summary: {} } if dates.empty?

    status_rows, tracker_rows, summary = compute_flow_trends(issues, dates)
    { status_rows: status_rows, tracker_rows: tracker_rows, dates: dates, summary: summary }
  end

  def sprint_duration_in_weeks(sprint)
    return 0.0 if sprint.nil? || sprint.start_date.blank? || sprint.due_date.blank?

    days = (sprint.due_date - sprint.start_date).to_i + 1
    (days / 7.0).round(2)
  end

  def sprint_blocked_duration_days(issues, sprint)
    return 0 if issues.empty? || sprint.nil?

    sprint_start = sprint.start_date&.beginning_of_day
    sprint_end = (sprint.due_date || User.current.today)&.end_of_day
    return 0 if sprint_start.blank? || sprint_end.blank? || sprint_end <= sprint_start

    issue_ids = issues.map(&:id)
    status_changes = load_attribute_changes(issue_ids, 'status_id')
    status_names_by_id = IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)

    total_hours = issues.sum do |issue|
      changes = status_changes[issue.id] || []
      transitions = changes.map { |c| { changed_at: c.changed_at, to_status: status_names_by_id[c.value.to_s] } }
      periods = build_periods(transitions)
      periods.select { |p| paused_status?(p[:status]) }.sum do |period|
        clipped_enter = [period[:enter], sprint_start].max
        clipped_exit = [period[:exit], sprint_end].min
        clipped_exit > clipped_enter ? ((clipped_exit - clipped_enter) / 3600.0) : 0
      end
    end

    (total_hours / 24.0).round(1)
  rescue StandardError
    0
  end

  def sprint_delivery_status_group(status_name)
    case status_role(status_name)
    when :pending, :on_hold
      'Stopped'
    when :done, :archived
      'Done'
    else
      'WIP'
    end
  end

  def sprint_delivery_core_status?(status_name)
    FLOW_STATUS_ORDER.include?(status_name)
  end

  def completed_sprint_status?(status_name)
    %i[done archived].include?(status_role(status_name))
  end

  def not_started_sprint_status?(status_name)
    %i[new todo].include?(status_role(status_name))
  end

  def sprint_delivery_overdue?(issue)
    return false if completed_sprint_status?(issue.status&.name)
    return false if issue.due_date.blank?

    issue.due_date < User.current.today
  end

  def carry_over_sprint_issue?(sprint, issue)
    return false if sprint.nil? || sprint.start_date.blank? || issue.due_date.blank?

    issue.due_date < sprint.start_date
  end

  def sprint_reference_matches?(sprint, original_sprint)
    original_normalized = normalize_sprint_reference(original_sprint)
    current_names = [
      sprint.id.to_s,
      "##{sprint.id}",
      sprint.subject.to_s
    ].map { |value| normalize_sprint_reference(value) }

    return true if current_names.include?(original_normalized)
    return true if sprint_calendar_alias_matches?(sprint, original_sprint)

    sprint_number = sprint_number_from(sprint.subject)
    return false if sprint_number.blank?
    return false unless sprint_number_from(original_sprint) == sprint_number

    sprint_prefix_matches?(sprint, original_sprint)
  end

  def sprint_calendar_alias_matches?(sprint, original_sprint)
    current_period = sprint_month_week_from_subject(sprint.subject)
    original_period = coded_sprint_month_week(original_sprint)
    return false if current_period.blank? || original_period.blank?
    return false unless current_period[:month] == original_period[:month]
    return false unless current_period[:week] == original_period[:week]

    sprint_year = sprint.start_date&.year || sprint.due_date&.year
    return false if sprint_year.blank?
    return false unless sprint_reference_year_matches?(sprint_year, original_period[:year])

    sprint_prefix_matches?(sprint, original_sprint)
  end

  def sprint_month_week_from_subject(subject)
    normalized = normalize_sprint_reference(subject)
    match = normalized.match(/\bsprint\s+(#{SPRINT_MONTH_PATTERN})\s+(?:w\s*)?(\d+)\b/)
    return if match.nil?

    { month: SPRINT_MONTH_NUMBERS[match[1]], week: match[2].to_i }
  end

  def coded_sprint_month_week(reference)
    normalized = normalize_sprint_reference(reference)
    match = normalized.match(/\b(\d{2}|\d{4})\s+(#{SPRINT_MONTH_PATTERN})\s+w\s*(\d+)\b/)
    return if match.nil?

    { year: match[1].to_i, month: SPRINT_MONTH_NUMBERS[match[2]], week: match[3].to_i }
  end

  def sprint_reference_year_matches?(sprint_year, reference_year)
    return sprint_year == reference_year if reference_year >= 100

    (sprint_year % 100) == reference_year
  end

  def normalize_sprint_reference(value)
    value.to_s.downcase.gsub(/[^a-z0-9]+/, ' ').squish
  end

  def sprint_number_from(value)
    text = value.to_s.downcase
    text[/\bsprint\s*#?\s*(\d+)\b/, 1].presence || text[/\bs\s*(\d+)\b/, 1].presence
  end

  def sprint_prefix_matches?(sprint, original_sprint)
    subject_prefix = sprint.subject.to_s.split(/-\s*sprint/i).first.to_s
    normalized_prefix = normalize_sprint_reference(subject_prefix)
    return true if normalized_prefix.blank?

    original_normalized = normalize_sprint_reference(original_sprint)
    prefix_tokens = normalized_prefix.split
    prefix_aliases = [
      normalized_prefix,
      prefix_tokens.map { |token| token[0] }.join,
      prefix_tokens.first.to_s[0, 3]
    ].reject(&:blank?)

    prefix_aliases.any? { |prefix| original_normalized.start_with?(prefix) || original_normalized.include?(" #{prefix} ") }
  end

  # ---------------------------------------------------------------
  # PMO CONTROL helpers
  # ---------------------------------------------------------------
  def compute_pmo_control_report
    health_report = compute_project_health_report
    _aging_rows, aging_totals = compute_aging_risk_report('owner')
    priority_rows, _priority_owner_rows, priority_totals = compute_priority_risk_report
    owner_rows, owner_totals = compute_owner_workload_report
    release_report = compute_release_readiness_report
    data_quality_report = compute_data_quality_report
    bug_start_date, bug_end_date = bug_analysis_period_dates
    bug_rows, bug_totals, = compute_bug_analysis_report(bug_start_date, bug_end_date, use_query: false)

    sprint = pmo_current_sprint
    sprint_report = sprint ? safe_compute_sprint_delivery_report(sprint, context: 'Project Control') : nil
    sprint_totals = sprint_report ? sprint_report[:totals] : {}

    open_issues = @query&.valid? ? dashboard_query_issues(include: [:status, :tracker, :priority, { custom_values: :custom_field }]).to_a : []
    return_rate = pmo_return_rate_from_issues(open_issues)
    critical_bugs_open = pmo_critical_bugs_open(bug_start_date, bug_end_date)
    high_priority_delivery_rate = pmo_high_priority_delivery_rate(sprint_report)
    open_technical_snapshot = pmo_open_technical_snapshot
    cross_project_risk_rows = pmo_cross_project_risk_rows(data_quality_report[:project_rows] || [])

    {
      report_date: User.current.today,
      health: health_report,
      aging: aging_totals,
      priority: priority_totals,
      owner_workload: owner_totals,
      owner_attention_rows: owner_rows.first(8),
      priority_rows: priority_rows.first(8),
      release: release_report,
      release_attention_rows: pmo_release_attention_rows(release_report[:rows]),
      data_quality: data_quality_report,
      data_quality_field_rows: data_quality_report[:field_rows].select { |row| row[:count].to_i.positive? }.first(8),
      bug_period: [bug_start_date, bug_end_date],
      bug: bug_totals,
      bug_rows: bug_rows,
      sprint: sprint,
      sprint_totals: sprint_totals,
      return_rate: return_rate,
      critical_bugs_open: critical_bugs_open,
      high_priority_delivery_rate: high_priority_delivery_rate,
      open_technical_snapshot: open_technical_snapshot,
      cross_project_risk_rows: cross_project_risk_rows,
      overall_status: pmo_control_status(aging_totals, priority_totals, release_report, data_quality_report),
      kpis: pmo_control_kpis(health_report, sprint_totals, aging_totals, priority_totals, release_report, data_quality_report, bug_totals, return_rate, critical_bugs_open, high_priority_delivery_rate),
      attention_items: pmo_control_attention_items(aging_totals, priority_totals, release_report, data_quality_report, bug_totals)
    }
  end

  def pmo_control_status(aging_totals, priority_totals, release_report, data_quality_report)
    data_totals = data_quality_report[:totals]

    risk_reasons = []
    risk_reasons << 'priority SLA risk exists' if priority_totals[:total_open].to_i.positive?
    risk_reasons << 'overdue tickets exist' if aging_totals[:overdue].to_i.positive?
    risk_reasons << 'stopped tickets exist' if aging_totals[:stopped].to_i.positive?
    risk_reasons << 'release risk exists' if release_report[:at_risk_versions].to_i.positive?
    risk_reasons << 'missing required data is high' if data_totals[:missing_required_percent].to_f >= 0.3

    return { label: 'Risk', tone: :red, note: risk_reasons.join(', ') } if risk_reasons.any?

    watch_reasons = []
    watch_reasons << '60d+ aging exists' if aging_totals[:bucket_60_plus].to_i.positive?
    watch_reasons << 'missing required data needs cleanup' if data_totals[:missing_required].to_i.positive?
    watch_reasons << 'stale updates exist' if data_totals[:tickets_without_updates].to_i.positive?

    return { label: 'Watch', tone: :orange, note: watch_reasons.join(', ') } if watch_reasons.any?

    { label: 'Good', tone: :green, note: 'No major PMO risk signals for the current filters' }
  end

  def pmo_control_kpis(health_report, sprint_totals, aging_totals, priority_totals, release_report, data_quality_report, bug_totals, return_rate, critical_bugs_open, high_priority_delivery_rate)
    data_totals = data_quality_report[:totals]
    blocked = aging_totals[:stopped].to_i
    technical_debt = sprint_totals[:technical_debt].to_i
    sprint_completion_rate = sprint_totals[:completion_rate]
    carry_over_rate = sprint_totals[:carry_over_rate]

    sprint_status_value = if sprint_totals.empty?
                            'No Sprint'
                          elsif sprint_completion_rate.to_f >= 0.8
                            'On Track'
                          elsif sprint_completion_rate.to_f >= 0.5
                            'At Risk'
                          else
                            'Behind'
                          end
    sprint_status_tone = sprint_totals.empty? ? :dim : (sprint_completion_rate.to_f >= 0.8 ? :green : (sprint_completion_rate.to_f >= 0.5 ? :orange : :red))

    [
      { label: 'Sprint Status', value: sprint_status_value, tone: sprint_status_tone, help: 'Current sprint health based on completion rate.', path: :sprint_delivery },
      { label: 'Sprint Completion Rate', value: sprint_totals.empty? ? '-' : pmo_percent_value(sprint_completion_rate.to_f), tone: sprint_completion_rate.to_f >= 0.8 ? :green : (sprint_completion_rate.to_f >= 0.5 ? :orange : :red), help: 'Committed tickets completed in the current sprint.', path: :sprint_delivery },
      { label: 'Carry-over (%)', value: sprint_totals.empty? ? '-' : pmo_percent_value(carry_over_rate.to_f), tone: carry_over_rate.to_f.positive? ? :orange : :dim, help: 'Percent of committed sprint tickets whose current due date is before the selected sprint start date.', path: :sprint_delivery },
      { label: 'Technical Debt', value: technical_debt, tone: technical_debt.positive? ? :orange : :dim, help: 'Open tickets that are carry-overs not yet completed.', path: :issues, scope: :total_open },
      { label: 'Blocked Tickets', value: blocked, tone: blocked.positive? ? :red : :dim, help: 'Tickets currently in Pending or On-Hold (stopped flow).', path: :issues, scope: :stopped },
      { label: 'Critical Bugs Open', value: critical_bugs_open, tone: critical_bugs_open.positive? ? :red : :dim, help: 'Open bugs with high impact rating or Urgent/Immediate priority.', path: :bug_analysis },
      { label: 'Return Rate (%)', value: pmo_percent_value(return_rate), tone: return_rate.to_f >= 0.2 ? :red : (return_rate.to_f.positive? ? :orange : :dim), help: 'Percent of completed tickets that were returned at least once.', path: :qa_returns },
      { label: 'High-Priority Delivery', value: pmo_percent_value(high_priority_delivery_rate), tone: high_priority_delivery_rate.to_f >= 0.8 ? :green : (high_priority_delivery_rate.to_f >= 0.5 ? :orange : :red), help: 'Percent of Urgent/Immediate tickets completed in the current sprint.', path: :sprint_delivery },
      { label: 'Missing Required Fields', value: pmo_percent_value(data_totals[:missing_required_percent]), tone: data_totals[:missing_required].to_i.positive? ? :red : :dim, help: 'Percent of open tickets missing at least one required planning field.', path: :data_quality },
      { label: 'No Update (%)', value: pmo_percent_value(data_totals[:tickets_without_updates_percent]), tone: data_totals[:tickets_without_updates].to_i.positive? ? :orange : :dim, help: 'Percent of open tickets not updated within the selected threshold.', path: :data_quality }
    ]
  end

  def pmo_control_attention_items(aging_totals, priority_totals, release_report, data_quality_report, bug_totals)
    data_totals = data_quality_report[:totals]
    items = [
      { label: 'Overdue open tickets', value: aging_totals[:overdue], tone: :red, path: :issues, scope: :overdue },
      { label: 'Stopped tickets', value: aging_totals[:stopped], tone: :red, path: :issues, scope: :stopped },
      { label: 'Urgent / Immediate open tickets', value: priority_totals[:total_open], tone: :red, path: :issues, scope: :priority_open },
      { label: 'Open tickets older than 60 days', value: aging_totals[:bucket_60_plus], tone: :orange, path: :issues, scope: :bucket_60_plus },
      { label: 'Tickets missing owner', value: data_totals[:missing_owner], tone: :red, path: :issues, scope: :missing_owner },
      { label: 'Tickets missing due date', value: data_totals[:missing_due_date], tone: :orange, path: :issues, scope: :missing_due_date },
      { label: 'Tickets without recent update', value: data_totals[:tickets_without_updates], tone: :orange, path: :issues, scope: :no_update },
      { label: 'At-risk releases', value: release_report[:at_risk_versions], tone: :red, path: :release_readiness },
      { label: 'Remaining bugs in selected period', value: bug_totals[:remaining], tone: :orange, path: :bug_analysis }
    ]

    items.select { |item| item[:value].to_i.positive? }
         .sort_by { |item| [-item[:value].to_i, item[:label]] }
         .first(8)
  end

  def pmo_release_attention_rows(rows)
    rows.select { |row| %i[red amber].include?(row[:risk]) }
        .sort_by { |row| [row[:risk] == :red ? 0 : 1, row[:due_date] || Date.new(9999, 12, 31), -row[:open].to_i, row[:name].to_s.downcase] }
        .first(8)
  end

  def pmo_percent_value(value)
    "#{(value.to_f * 100).round(1)}%"
  end

  def pmo_current_sprint
    Issue.visible(User.current).includes(:status, :tracker, :fixed_version, { custom_values: :custom_field })
         .where(project_id: project_and_subproject_ids)
         .joins(:tracker)
         .where(trackers: { name: 'Sprint' })
         .reject { |issue| issue.status&.is_closed? }
         .max_by { |issue| [issue.start_date || Date.new(0, 1, 1), issue.id] }
  rescue StandardError
    nil
  end

  def pmo_return_rate_from_issues(issues)
    return 0.0 if issues.empty?

    done_issues = issues.select { |issue| %i[done archived].include?(status_role(issue.status&.name)) }
    return 0.0 if done_issues.empty?

    issue_ids = done_issues.map(&:id)
    returned_status_names = STATUS_NAMES.fetch(:feedback, []) + STATUS_NAMES.fetch(:review, []) + STATUS_NAMES.fetch(:ready_merge, []) + STATUS_NAMES.fetch(:final_check, [])
    returned_status_ids = IssueStatus.where(name: returned_status_names).pluck(:id).map(&:to_s)
    return 0.0 if returned_status_ids.empty?

    returned_ids = JournalDetail.joins(:journal)
                                .where(journals: { journalized_type: 'Issue', journalized_id: issue_ids },
                                       property: 'attr', prop_key: 'status_id',
                                       old_value: returned_status_ids)
                                .pluck('journals.journalized_id')
                                .map(&:to_i)
                                .uniq
    ratio(returned_ids.size, done_issues.size)
  rescue StandardError
    0.0
  end

  def pmo_critical_bugs_open(bug_start_date, bug_end_date)
    bugs = Issue.visible(User.current).includes(:status, :priority, { custom_values: :custom_field })
                .where(project_id: project_and_subproject_ids)
                .joins(:tracker)
                .where(trackers: { name: 'Bug' })
                .reject { |issue| issue.status&.is_closed? }

    period_end = bug_end_date.end_of_day
    bugs.count do |issue|
      next false if issue.created_on > period_end

      impact = issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i
      impact >= 3 || priority_performance_ticket?(issue)
    end
  rescue StandardError
    0
  end

  def pmo_high_priority_delivery_rate(sprint_report)
    return 0.0 if sprint_report.nil?

    issues = sprint_report[:issues] || []
    priority_issues = issues.select { |issue| priority_performance_ticket?(issue) }
    return 0.0 if priority_issues.empty?

    done = priority_issues.count { |issue| completed_sprint_status?(issue.status&.name) }
    ratio(done, priority_issues.size)
  end

  def pmo_open_technical_snapshot
    projects = Project.where(id: project_and_subproject_ids).to_a
    technical_tracker_names = TRACKER_FAMILY_DEFINITIONS[:internal][:tracker_names]

    projects.map do |project|
      issues = Issue.visible(User.current).includes(:status)
                    .joins(:tracker)
                    .where(project_id: project.id)
                    .where(trackers: { name: technical_tracker_names })
                    .reject { |issue| issue.status&.is_closed? }

      total_open = issues.size
      next nil if total_open.zero?

      backlog_issues = issues.select { |i| %i[new todo].include?(status_role(i.status&.name)) }
      under_work_issues = issues.select { |i| %i[in_progress returned].include?(status_role(i.status&.name)) }
      ongoing_issues = issues.select { |i| %i[feedback review ready_merge final_check].include?(status_role(i.status&.name)) }
      stopped_issues = issues.select { |i| paused_status?(i.status&.name) }

      {
        project_id: project.id,
        project_name: project.name,
        total_open: total_open,
        issue_ids: issues.map(&:id),
        backlog: backlog_issues.size,
        backlog_issue_ids: backlog_issues.map(&:id),
        backlog_percent: ratio(backlog_issues.size, total_open),
        under_work: under_work_issues.size,
        under_work_issue_ids: under_work_issues.map(&:id),
        under_work_percent: ratio(under_work_issues.size, total_open),
        ongoing: ongoing_issues.size,
        ongoing_issue_ids: ongoing_issues.map(&:id),
        ongoing_percent: ratio(ongoing_issues.size, total_open),
        stopped: stopped_issues.size,
        stopped_issue_ids: stopped_issues.map(&:id),
        stopped_percent: ratio(stopped_issues.size, total_open)
      }
    end.compact.sort_by { |row| [-row[:total_open], row[:project_name].to_s.downcase] }
  rescue StandardError
    []
  end

  def pmo_cross_project_risk_rows(data_quality_project_rows)
    return [] if data_quality_project_rows.empty?

    sprint_completion_by_project = {}
    carry_over_by_project = {}

    data_quality_project_rows.map do |dq_row|
      sprint = begin
        Issue.visible(User.current).joins(:tracker)
             .where(project_id: dq_row[:project_id])
             .where(trackers: { name: 'Sprint' })
             .reject { |i| i.status&.is_closed? }
             .max_by { |i| [i.start_date || Date.new(0, 1, 1), i.id] }
      rescue StandardError
        nil
      end

      sprint_status = sprint ? 'Active' : 'No Sprint'
      completion_pct = sprint_completion_by_project[dq_row[:project_id]] || 0.0
      carry_over_pct = carry_over_by_project[dq_row[:project_id]] || 0.0

      paused_names = STATUS_NAMES.fetch(:pending, []) + STATUS_NAMES.fetch(:on_hold, [])
      paused_status_ids = IssueStatus.where(name: paused_names).pluck(:id)
      blocked = paused_status_ids.any? ? Issue.visible(User.current).where(project_id: dq_row[:project_id], status_id: paused_status_ids).count : 0
      blocked = blocked rescue 0

      overall_risk = if dq_row[:missing_required_percent].to_f >= 0.3 || blocked.positive?
                       'Risk'
                     elsif dq_row[:no_update_percent].to_f >= 0.2
                       'Watch'
                     else
                       'Good'
                     end

      {
        project_name: dq_row[:project_name],
        sprint_status: sprint_status,
        completion_percent: completion_pct,
        carry_over_percent: carry_over_pct,
        blocked_tickets: blocked,
        missing_fields_percent: dq_row[:missing_required_percent].to_f,
        no_update_percent: dq_row[:no_update_percent].to_f,
        overall_risk: overall_risk,
        risk_tone: overall_risk == 'Risk' ? :red : (overall_risk == 'Watch' ? :orange : :green)
      }
    end.sort_by { |row| [row[:overall_risk] == 'Risk' ? 0 : (row[:overall_risk] == 'Watch' ? 1 : 2), row[:project_name].to_s.downcase] }
  rescue StandardError
    []
  end

  # ---------------------------------------------------------------
  # FIND PROJECT (standard Redmine pattern)
  # ---------------------------------------------------------------
  def find_project
    @project = Project.find(params[:project_id])
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def build_query
    build_query_from(sprint_drilldown_query_params)
  end

  def build_query_from(query_params, use_default_query: true)
    base_query =
      if query_params[:query_id].present? || query_params['query_id'].present?
        IssueQuery.visible.where(project_id: [nil, @project.id]).find_by(id: query_params[:query_id] || query_params['query_id'])
      else
        use_default_query ? IssueQuery.default(project: @project, user: User.current) : nil
      end

    @query = (base_query || IssueQuery.new(name: '_'))
    @query.project = @project
    @query.build_from_params(query_params, project: @project)
    # Include all descendants by default, even when Redmine's global Issues
    # setting hides subprojects. An explicit saved/report filter can narrow it.
    @query.add_filter('subproject_id', '*', ['']) unless @query.has_filter?('subproject_id')

    unless query_params[:query_id].present? || query_params['query_id'].present? || query_params[:c].present? || query_params['c'].present? || query_params.dig(:query, :column_names).present? || query_params.dig('query', 'column_names').present?
      @query.column_names = [:id, :subject, :status, "cf_#{TICKET_OWNER_CF_ID}"]
    end
  end

  def ticket_journey_drilldown_active?(query_params = params)
    query_params[:sprint_issue_ids].present? ||
      query_params['sprint_issue_ids'].present? ||
      query_params[:tj_issue_ids].present? ||
      query_params['tj_issue_ids'].present?
  end

  def sprint_drilldown_query_params
    return params unless ticket_journey_drilldown_active?

    query_params = params.to_unsafe_h.deep_dup.deep_stringify_keys
    operators = (query_params['op'] || {}).deep_stringify_keys

    # Sprint drill-downs are controlled by sprint_issue_ids; a carried "open"
    # status filter is only visual noise and can change the result when applied.
    remove_query_param_filter(query_params, 'status_id') if operators['status_id'] == 'o'
    query_params['set_filter'] = '1'
    query_params['f'] = Array(query_params['f']).map(&:to_s).reject(&:blank?)
    query_params
  end

  def completed_status_query_params
    query_params = params.to_unsafe_h.deep_dup.deep_stringify_keys
    filters = Array(query_params['f']).map(&:to_s)
    operators = (query_params['op'] || {}).deep_dup.deep_stringify_keys
    values = (query_params['v'] || {}).deep_dup.deep_stringify_keys

    filters.delete('status_id')
    operators.delete('status_id')
    values.delete('status_id')

    filters << 'status_id'
    operators['status_id'] = 'c'
    values['status_id'] = ['']
    query_params['set_filter'] = '1'
    query_params['f'] = filters
    query_params['op'] = operators
    query_params['v'] = values
    query_params
  end

  def pmo_control_default_query_params
    query_params = params.to_unsafe_h.deep_dup.deep_stringify_keys
    return query_params if query_params['query_id'].present?

    filters = Array(query_params['f']).map(&:to_s).reject(&:blank?)
    return query_params if filters.include?('status_id')

    status_ids = planned_active_status_ids.map(&:to_s)
    return query_params if status_ids.empty?

    query_params['set_filter'] = '1'
    query_params['f'] = filters + ['status_id']
    query_params['op'] ||= {}
    query_params['v'] ||= {}
    query_params['op']['status_id'] = '='
    query_params['v']['status_id'] = status_ids
    query_params
  end

  def planned_active_status_ids
    @planned_active_status_ids ||= IssueStatus.all.select { |status| planned_active_status?(status.name) }.map(&:id)
  end

  def planned_active_status?(status_name)
    role = status_role(status_name)
    PROJECT_HEALTH_ACTIVE_STATUS_ROLES.include?(role) || role == :returned || paused_status?(status_name)
  end

  def project_and_subproject_ids
    @project_and_subproject_ids ||= TicketJourney::DashboardScope.projects(@project, User.current).pluck(:id)
  end

  def dashboard_query_issues(options = {})
    @query.issues(options.merge(conditions: { issues: { project_id: project_and_subproject_ids } }))
  end

  def load_issue_detail(issue_id)
    return if issue_id.blank?

    @detail_issue_id = issue_id.to_s
    @issue = Issue.visible(User.current).includes(:status, :author, :assigned_to, :tracker).find_by(id: issue_id)
    if @issue.nil?
      @detail_issue_error = "Issue ##{issue_id} was not found."
      return
    end

    unless project_and_subproject_ids.include?(@issue.project_id)
      @detail_issue_error = "Issue ##{issue_id} does not belong to this project."
      @issue = nil
      return
    end

    @tracker_family_key = tracker_family_for_issue(@issue)
    if User.current.allowed_to?(:view_ticket_journey, @issue.project)
      @return_reason_field = TicketJourneyReturnReasonAssignment.field_for(@issue)
      @return_history = TicketJourneyReturnReasonAssignment.incidents(@issue) if @return_reason_field
      @can_assign_return_reason = [@project, @issue.project].all? { |project| User.current.allowed_to?(:manage_return_reason_assignments, project) }
      @return_history_actors = User.where(id: Array(@return_history).flat_map { |event| [event[:user_id], *event[:reason_assignment_history].map(&:user_id)] }.compact.uniq).index_by(&:id)
    end
    @duration_data = compute_issue_durations(@issue)
    @transitions = load_transitions(@issue)[@issue.id] || []
    @status_change_count = @transitions.count { |transition| !transition[:synthetic] }
    @assignment_periods = load_assignment_periods(@issue)
    @history_summary_until = terminal_time_for_periods(@duration_data[:periods] || [])
    status_summary_periods = clipped_periods(@duration_data[:periods] || [], @history_summary_until, exclude_terminal: true)
    assignment_summary_periods = clipped_periods(@assignment_periods, @history_summary_until)
    assignment_summary_periods = remove_pause_time_from_periods(
      assignment_summary_periods,
      pause_periods_for_summary(status_summary_periods, @tracker_family_key)
    )
    @history_summary_total = status_summary_periods.sum { |period| period_hours(period) }
    @status_time_summary = summarize_named_periods(status_summary_periods, :status)
    @assignment_time_summary = summarize_named_periods(assignment_summary_periods, :assignee)
  end

  def prepare_owner_role_filter
    @owner_roles = Role.joins(member_roles: :member)
                       .where(members: { project_id: project_and_subproject_ids })
                       .distinct
                       .order(:position, :name)

    requested_role_id = params[:ticket_owner_role_id].presence
    developer_role = @owner_roles.find { |role| role.name.casecmp('Developer').zero? }
    @selected_owner_role =
      if requested_role_id == 'all'
        nil
      elsif requested_role_id.present?
        @owner_roles.find { |role| role.id == requested_role_id.to_i } || developer_role
      else
        developer_role
      end

    @selected_owner_role_option = requested_role_id == 'all' || @selected_owner_role.nil? ? 'all' : @selected_owner_role.id
  end

  # ---------------------------------------------------------------
  # STATUS NAME CONFIGURATION
  # ---------------------------------------------------------------
  STATUS_NAMES = {
    new:          ['New'],
    todo:         ['To-Do'],
    returned:     ['Returned'],
    in_progress:  ['In Progress', 'Inprogress'],
    feedback:     ['Feedback'],
    review:       ['Review'],
    pending:      ['Pending'],
    ready_merge:  ['Ready to Merge'],
    final_check:  ['Final Check'],
    on_hold:      ['On-Hold'],
    ongoing:      ['Ongoing'],
    archived:     ['Archived'],
    done:         ['Done / Closed'],
  }.freeze

  def status_role(status_name)
    return :unknown if status_name.nil?
    n = status_name.to_s.downcase.strip
    STATUS_NAMES.each do |role, names|
      return role if names.any? { |sn| sn.downcase == n }
    end
    :unknown
  end

  def tracker_family_for_issue(issue)
    tracker_name = issue.tracker&.name.to_s

    TRACKER_FAMILY_DEFINITIONS.each do |family_key, definition|
      return family_key if definition[:tracker_names].include?(tracker_name)
    end

    :internal
  end

  # ---------------------------------------------------------------
  # LOAD TRANSITIONS for a set of issues (or single issue)
  # ---------------------------------------------------------------
  def load_transitions(scope_or_issue)
    if scope_or_issue.is_a?(Issue)
      issues_list = [scope_or_issue]
    elsif scope_or_issue.is_a?(Array)
      issues_list = scope_or_issue
    else
      issues_list = scope_or_issue.to_a
    end

    issue_ids = issues_list.map(&:id)
    return {} if issue_ids.empty?

    rows = ActiveRecord::Base.connection.select_all(<<~SQL)
      SELECT
        i.id                AS issue_id,
        i.subject           AS issue_subject,
        i.created_on        AS issue_created_on,
        j.created_on        AS changed_at,
        j.id                AS journal_id,
        jd.id               AS journal_detail_id,
        j.notes             AS notes,
        s_from.name         AS from_status,
        s_to.name           AS to_status,
        u.login             AS changed_by,
        u.firstname         AS changed_by_firstname,
        u.lastname          AS changed_by_lastname
      FROM issues i
      JOIN journals j
        ON j.journalized_id   = i.id
        AND j.journalized_type = 'Issue'
      JOIN journal_details jd
        ON jd.journal_id = j.id
        AND jd.property  = 'attr'
        AND jd.prop_key  = 'status_id'
      LEFT JOIN issue_statuses s_from ON s_from.id = CAST(jd.old_value AS UNSIGNED)
      LEFT JOIN issue_statuses s_to   ON s_to.id   = CAST(jd.value AS UNSIGNED)
      LEFT JOIN users u ON u.id = j.user_id
      WHERE i.id IN (#{issue_ids.join(',')})
      ORDER BY i.id, j.created_on ASC, j.id ASC, jd.id ASC
    SQL

    by_issue = Hash.new { |h, k| h[k] = [] }
    rows_by_issue = rows.group_by { |row| row['issue_id'].to_i }

    issues_list.each do |iss|
      issue_rows = rows_by_issue[iss.id] || []
      first_row = issue_rows.first

      initial_status =
        if first_row && first_row['from_status'].present?
          first_row['from_status']
        elsif first_row && first_row['to_status'].present?
          first_row['to_status']
        else
          iss.status.name
        end

      by_issue[iss.id] << {
        issue_id: iss.id,
        issue_subject: iss.subject,
        changed_at: iss.created_on,
        from_status: nil,
        to_status: initial_status,
        changed_by: iss.author&.login,
        changed_by_name: iss.author&.name,
        notes: nil,
        synthetic: true
      }

      issue_rows.each do |row|
        by_issue[iss.id] << {
          issue_id: iss.id,
          issue_subject: row['issue_subject'],
          journal_id: row['journal_id'].to_i,
          journal_detail_id: row['journal_detail_id'].to_i,
          changed_at: row['changed_at'].is_a?(String) ? Time.parse(row['changed_at']) : row['changed_at'],
          from_status: row['from_status'],
          to_status: row['to_status'],
          changed_by: row['changed_by'],
          changed_by_name: "#{row['changed_by_firstname']} #{row['changed_by_lastname']}".strip,
          notes: row['notes'],
          synthetic: false
        }
      end
    end

    by_issue
  end
  # ---------------------------------------------------------------
  # COMPUTE DURATIONS FOR ALL ISSUES
  # ---------------------------------------------------------------
  def compute_all_durations
    return [] unless @query&.valid?

    issues = dashboard_query_issues(
      order: @query.sort_clause.presence || "#{Issue.table_name}.id DESC",
      include: [:status, :author, :assigned_to, :tracker, :priority, { custom_values: :custom_field }]
    )
    issues = filter_sprint_drilldown_issues(issues)
    all_transitions = load_transitions(issues)

    issues.map do |issue|
      family_key = tracker_family_for_issue(issue)
      transitions = all_transitions[issue.id] || []
      durations = calculate_durations_for_family(family_key, transitions)
      terminal_time = terminal_time_for_periods(durations[:periods] || [])

      {
        issue: issue,
        family_key: family_key,
        durations: durations,
        lead_time_hours: lead_time_hours(issue, terminal_time)
      }
    end
  end

  def lead_time_hours(issue, terminal_time)
    return 0.0 if issue.created_on.blank? || terminal_time.blank? || terminal_time <= issue.created_on

    ((terminal_time - issue.created_on) / 3600.0).round(2)
  end

  def filter_sprint_drilldown_issues(issues)
    raw_issue_ids = params[:sprint_issue_ids].presence || params[:tj_issue_ids].presence
    return issues if raw_issue_ids.blank?

    issue_ids = raw_issue_ids.to_s.split(',').map(&:to_i).reject(&:zero?)
    return [] if issue_ids.empty?

    allowed_ids = issue_ids.to_set
    issues.select { |issue| allowed_ids.include?(issue.id) }
  end

  def compute_project_health_report
    issues = project_health_issues
    open_issues = issues.reject { |issue| issue.status&.is_closed? }

    technical_issues = open_issues.select { |issue| technical_tracker?(issue.tracker&.name) }
    planned_issues = open_issues.select { |issue| planned_work_issue?(issue) }
    task_issues = open_issues.select { |issue| task_tracker?(issue.tracker&.name) }
    milestone_issues = open_issues.select { |issue| milestone_tracker?(issue.tracker&.name) }

    {
      report_date: User.current.today,
      project_count: project_and_subproject_ids.size,
      total_open: open_issues.size,
      issue_ids: open_issues.map(&:id),
      technical: technical_health_block(technical_issues),
      planned: planned_health_block(planned_issues),
      tasks: task_health_block(task_issues),
      milestones: milestone_health_block(milestone_issues)
    }
  end

  def project_health_issues
    return [] unless @query&.valid?

    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :tracker, { custom_values: :custom_field }]
    )
  end

  def compute_owner_workload_report(role_id: nil)
    return [[], empty_owner_workload_totals] unless @query&.valid?

    today = User.current.today
    allowed_owner_values = ticket_owner_values_for_role(role_id)
    issues = owner_workload_issues.reject do |issue|
      owner_value, = ticket_owner_info(issue)
      allowed_owner_values && !allowed_owner_values.include?(owner_value.to_s)
    end
    owner_ages = ticket_owner_durations(issues, today)

    rows = Hash.new do |hash, owner_key|
      owner_value, owner_name = owner_key
      hash[owner_key] = {
        owner_value: owner_value,
        owner: owner_name,
        total_open: 0,
        technical_open: 0,
        task_open: 0,
        container_open: 0,
        stopped: 0,
        overdue: 0,
        priority_open: 0,
        no_due_date: 0,
        age_sum: 0,
        age_count: 0,
        oldest_age: nil,
        avg_age: nil
      }
    end

    issues.each do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      row = rows[[owner_value, owner_name]]
      age_days = owner_ages[issue.id]

      row[:total_open] += 1
      row[:technical_open] += 1 if technical_tracker?(issue.tracker&.name)
      row[:task_open] += 1 if task_tracker?(issue.tracker&.name)
      row[:container_open] += 1 if container_tracker?(issue.tracker&.name)
      row[:stopped] += 1 if paused_status?(issue.status&.name)
      row[:overdue] += 1 if issue.due_date.present? && issue.due_date < today
      row[:priority_open] += 1 if priority_performance_ticket?(issue)
      row[:no_due_date] += 1 if issue.due_date.blank?
      if age_days
        row[:age_sum] += age_days
        row[:age_count] += 1
        row[:oldest_age] = [row[:oldest_age], age_days].compact.max
      end
    end

    owner_rows = rows.values.map do |row|
      row[:avg_age] = row[:age_count].positive? ? row[:age_sum].to_f / row[:age_count] : nil
      row
    end

    totals = {
      owners: owner_rows.size,
      total_open: owner_rows.sum { |row| row[:total_open] },
      technical_open: owner_rows.sum { |row| row[:technical_open] },
      container_open: owner_rows.sum { |row| row[:container_open] },
      stopped: owner_rows.sum { |row| row[:stopped] },
      overdue: owner_rows.sum { |row| row[:overdue] },
      priority_open: owner_rows.sum { |row| row[:priority_open] }
    }

    [sort_owner_workload_rows(owner_rows), totals]
  end

  def empty_owner_workload_totals
    { owners: 0, total_open: 0, technical_open: 0, container_open: 0, stopped: 0, overdue: 0, priority_open: 0 }
  end

  def owner_workload_issues
    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :tracker, :priority, { custom_values: :custom_field }]
    ).reject { |issue| issue.status&.is_closed? }
  end

  def time_utilization_period_dates
    start_date = parse_report_date(params[:time_start_date]) || User.current.today.beginning_of_month
    end_date = parse_report_date(params[:time_end_date]) || User.current.today

    start_date, end_date = end_date, start_date if start_date > end_date
    [start_date, end_date]
  end

  def compute_time_utilization_report(start_date, end_date)
    return empty_time_utilization_report(start_date, end_date) unless @query&.valid?

    issues = dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :tracker, :priority, :fixed_version, { custom_values: :custom_field }]
    )
    issues = filter_sprint_drilldown_issues(issues)
    issue_ids = issues.map(&:id)
    entries = time_utilization_entries(issue_ids, start_date, end_date)
    entries_by_issue_id = entries.group_by(&:issue_id)
    hours_by_issue_id = entries_by_issue_id.transform_values { |rows| rows.sum { |entry| entry.hours.to_f } }
    issues_with_time = issues.select { |issue| hours_by_issue_id[issue.id].to_f.positive? }
    duration_by_issue_id = time_utilization_duration_by_issue(issues_with_time)
    total_hours = hours_by_issue_id.values.sum
    total_calendar_hours = issues_with_time.sum { |issue| duration_by_issue_id.dig(issue.id, :calendar_hours).to_f }
    estimated_hours = issues_with_time.sum { |issue| issue.estimated_hours.to_f }
    scope_rows = time_utilization_scope_rows(issues_with_time, hours_by_issue_id)
    owner_rows = time_utilization_owner_rows(issues_with_time, hours_by_issue_id, entries_by_issue_id)
    activity_rows = time_utilization_activity_rows(entries, total_hours)
    ticket_rows = time_utilization_ticket_rows(issues_with_time, hours_by_issue_id, entries_by_issue_id, duration_by_issue_id)

    {
      start_date: start_date,
      end_date: end_date,
      totals: {
        issue_count: issues.size,
        issues_with_time: issues_with_time.size,
        owners: owner_rows.size,
        entry_count: entries.size,
        spent_hours: total_hours,
        estimated_hours: estimated_hours,
        calendar_hours: total_calendar_hours,
        avg_spent_per_issue: ratio(total_hours, issues_with_time.size),
        avg_calendar_hours: ratio(total_calendar_hours, issues_with_time.size),
        spent_estimate_ratio: ratio(total_hours, estimated_hours),
        spent_calendar_ratio: ratio(total_hours, total_calendar_hours),
        sprint_hours: scope_rows.find { |row| row[:key] == :sprint }&.fetch(:hours, 0.0).to_f,
        general_hours: scope_rows.find { |row| row[:key] == :general }&.fetch(:hours, 0.0).to_f,
        container_hours: scope_rows.find { |row| row[:key] == :container }&.fetch(:hours, 0.0).to_f
      },
      scope_rows: scope_rows,
      owner_rows: owner_rows,
      activity_rows: activity_rows,
      ticket_rows: ticket_rows
    }
  end

  def empty_time_utilization_report(start_date, end_date)
    {
      start_date: start_date,
      end_date: end_date,
      totals: {
        issue_count: 0,
        issues_with_time: 0,
        owners: 0,
        entry_count: 0,
        spent_hours: 0.0,
        estimated_hours: 0.0,
        calendar_hours: 0.0,
        avg_spent_per_issue: 0.0,
        avg_calendar_hours: 0.0,
        spent_estimate_ratio: 0.0,
        spent_calendar_ratio: 0.0,
        sprint_hours: 0.0,
        general_hours: 0.0,
        container_hours: 0.0
      },
      scope_rows: [],
      owner_rows: [],
      activity_rows: [],
      ticket_rows: []
    }
  end

  def time_utilization_entries(issue_ids, start_date, end_date)
    return [] if issue_ids.empty?

    scope = TimeEntry.includes(:user, :activity).where(issue_id: issue_ids)
    scope = scope.where("#{TimeEntry.table_name}.spent_on >= ?", start_date) if start_date.present?
    scope = scope.where("#{TimeEntry.table_name}.spent_on <= ?", end_date) if end_date.present?
    scope.order("#{TimeEntry.table_name}.spent_on ASC", "#{TimeEntry.table_name}.id ASC").to_a
  end

  def time_utilization_duration_by_issue(issues)
    transitions_by_issue = load_transitions(issues)

    issues.each_with_object({}) do |issue, memo|
      family_key = tracker_family_for_issue(issue)
      durations = calculate_durations_for_family(family_key, transitions_by_issue[issue.id] || [])
      memo[issue.id] = {
        family_key: family_key,
        calendar_hours: durations[:CALENDAR_TOTAL].to_f,
        cycle_hours: durations[:TOTAL].to_f
      }
    end
  end

  def planning_complexity_owner_rows(issues, spent_hours_by_issue_id)
    rows = Hash.new do |hash, owner|
      hash[owner] = {
        owner: owner,
        issue_ids: [],
        tickets: 0,
        complexity_weight: 0.0,
        pm_estimate_hours: 0.0,
        owner_estimate_hours: 0.0,
        spent_hours: 0.0
      }
    end

    issues.each do |issue|
      owner = ticket_owner_info(issue).last.presence || 'Unassigned'
      row = rows[owner]
      row[:issue_ids] << issue.id
      row[:tickets] += 1
      row[:complexity_weight] += complexity_weight(issue)
      row[:pm_estimate_hours] += issue.estimated_hours.to_f
      row[:owner_estimate_hours] += ticket_owner_estimation_hours(issue)
      row[:spent_hours] += spent_hours_by_issue_id[issue.id].to_f
    end

    rows.values.map do |row|
      row[:average_complexity] = row[:tickets].positive? ? row[:complexity_weight] / row[:tickets] : 0.0
      row[:spent_per_complexity] = row[:complexity_weight].positive? ? row[:spent_hours] / row[:complexity_weight] : 0.0
      row
    end.sort_by { |row| [-row[:complexity_weight], row[:owner].to_s] }
  end

  def planning_feature_impact_issues(issues)
    issues.select do |issue|
      tracker_name = issue.tracker&.name.to_s
      tracker_name == 'Feature' || tracker_name == 'Change Request / Improvement' || tracker_name == 'Change Request'
    end
  end

  def planning_feature_impact_totals(issues, spent_hours_by_issue_id)
    {
      issue_ids: issues.map(&:id),
      tickets: issues.size,
      complexity_weight: issues.sum { |issue| complexity_weight(issue) },
      pm_estimate_hours: issues.sum { |issue| issue.estimated_hours.to_f },
      owner_estimate_hours: issues.sum { |issue| ticket_owner_estimation_hours(issue) },
      spent_hours: issues.sum { |issue| spent_hours_by_issue_id[issue.id].to_f }
    }
  end

  def planning_feature_impact_rows(issues, spent_hours_by_issue_id)
    total_visible = issues.size

    rows = Hash.new do |hash, impact|
      hash[impact] = {
        impact: impact,
        issue_ids: [],
        tickets: 0,
        complexity_weight: 0.0,
        pm_estimate_hours: 0.0,
        owner_estimate_hours: 0.0,
        spent_hours: 0.0
      }
    end

    issues.each do |issue|
      feature_impact_values(issue).each do |impact|
        row = rows[impact]
        row[:issue_ids] << issue.id
        row[:tickets] += 1
        row[:complexity_weight] += complexity_weight(issue)
        row[:pm_estimate_hours] += issue.estimated_hours.to_f
        row[:owner_estimate_hours] += ticket_owner_estimation_hours(issue)
        row[:spent_hours] += spent_hours_by_issue_id[issue.id].to_f
      end
    end

    rows.values.map do |row|
      row[:share] = ratio(row[:tickets], total_visible)
      row
    end.sort_by { |row| [row[:impact] == 'Missing Feature Impact' ? 1 : 0, -row[:tickets], row[:impact].to_s] }
  end

  def feature_impact_values(issue)
    values = issue.custom_values
                  .select { |custom_value| custom_value.custom_field_id == FEATURE_IMPACT_CHECKLIST_CF_ID }
                  .map { |custom_value| custom_value.value.to_s.strip }
                  .reject(&:blank?)
                  .uniq
    values.presence || ['Missing Feature Impact']
  end

  def time_utilization_scope_rows(issues, hours_by_issue_id)
    total_hours = hours_by_issue_id.values.sum
    rows = time_utilization_scope_definitions.transform_values do |definition|
      definition.merge(issue_ids: [], issue_count: 0, hours: 0.0)
    end

    issues.each do |issue|
      key = time_utilization_scope_key(issue)
      row = rows[key]
      row[:issue_ids] << issue.id
      row[:issue_count] += 1
      row[:hours] += hours_by_issue_id[issue.id].to_f
    end

    rows.values.map do |row|
      row[:share] = ratio(row[:hours], total_hours)
      row
    end.sort_by { |row| [-row[:hours].to_f, row[:label].to_s.downcase] }
  end

  def time_utilization_owner_rows(issues, hours_by_issue_id, entries_by_issue_id)
    total_hours = hours_by_issue_id.values.sum
    rows = Hash.new do |hash, owner_key|
      owner_value, owner_name = owner_key
      hash[owner_key] = {
        owner_value: owner_value,
        owner: owner_name,
        issue_ids: [],
        issue_count: 0,
        entry_count: 0,
        spent_hours: 0.0,
        sprint_hours: 0.0,
        general_hours: 0.0,
        container_hours: 0.0,
        estimated_hours: 0.0
      }
    end

    issues.each do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      row = rows[[owner_value, owner_name]]
      hours = hours_by_issue_id[issue.id].to_f
      scope_key = time_utilization_scope_key(issue)

      row[:issue_ids] << issue.id
      row[:issue_count] += 1
      row[:entry_count] += Array(entries_by_issue_id[issue.id]).size
      row[:spent_hours] += hours
      row[:estimated_hours] += issue.estimated_hours.to_f
      row[:sprint_hours] += hours if scope_key == :sprint
      row[:general_hours] += hours if scope_key == :general
      row[:container_hours] += hours if scope_key == :container
    end

    rows.values.map do |row|
      row[:share] = ratio(row[:spent_hours], total_hours)
      row[:estimate_ratio] = ratio(row[:spent_hours], row[:estimated_hours])
      row
    end.sort_by { |row| [-row[:spent_hours].to_f, row[:owner].to_s.downcase] }
  end

  def time_utilization_activity_rows(entries, total_hours)
    rows = Hash.new do |hash, activity_name|
      hash[activity_name] = {
        activity: activity_name,
        entry_count: 0,
        issue_ids: [],
        hours: 0.0
      }
    end

    entries.each do |entry|
      activity_name = entry.activity&.name.presence || 'No Activity'
      row = rows[activity_name]
      row[:entry_count] += 1
      row[:issue_ids] << entry.issue_id
      row[:hours] += entry.hours.to_f
    end

    rows.values.map do |row|
      row[:issue_ids] = row[:issue_ids].compact.uniq
      row[:issue_count] = row[:issue_ids].size
      row[:share] = ratio(row[:hours], total_hours)
      row
    end.sort_by { |row| [-row[:hours].to_f, row[:activity].to_s.downcase] }
  end

  def time_utilization_ticket_rows(issues, hours_by_issue_id, entries_by_issue_id, duration_by_issue_id)
    issues.map do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      entries = Array(entries_by_issue_id[issue.id])
      spent_hours = hours_by_issue_id[issue.id].to_f
      calendar_hours = duration_by_issue_id.dig(issue.id, :calendar_hours).to_f

      {
        issue: issue,
        owner_value: owner_value,
        owner: owner_name,
        scope_label: time_utilization_scope_definitions[time_utilization_scope_key(issue)][:label],
        original_sprint: issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence || '-',
        spent_hours: spent_hours,
        estimated_hours: issue.estimated_hours.to_f,
        calendar_hours: calendar_hours,
        spent_calendar_ratio: ratio(spent_hours, calendar_hours),
        activity_names: entries.map { |entry| entry.activity&.name.presence || 'No Activity' }.uniq
      }
    end.sort_by { |row| [-row[:spent_hours].to_f, row[:issue].id] }
  end

  def time_utilization_scope_definitions
    {
      sprint: { key: :sprint, label: 'Sprint Tickets', note: 'Tickets with Ticket Original Sprint' },
      general: { key: :general, label: 'General / Out-of-Sprint Tickets', note: 'Non-container tickets without Ticket Original Sprint' },
      container: { key: :container, label: 'Container / Planning Tickets', note: 'Sprint, EPIC / SDLC, User Story, or milestone container work' }
    }
  end

  def time_utilization_scope_key(issue)
    return :container if container_tracker?(issue.tracker&.name) || milestone_tracker?(issue.tracker&.name)

    original_sprint = issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value
    original_sprint.present? ? :sprint : :general
  end

  def compute_aging_risk_report(group_by, calculation = aging_calculation_param)
    return [[], empty_aging_risk_totals] unless @query&.valid?

    today = User.current.today
    issues = aging_risk_issues
    owner_ages = calculation == 'development' ? ticket_owner_durations(issues, today) : {}
    transitions_by_issue = calculation == 'planning' ? load_transitions(issues) : {}
    rows = Hash.new do |hash, group_key|
      group_value, group_label = group_key
      hash[group_key] = empty_aging_risk_row(group_by, group_value, group_label)
    end

    issues.each do |issue|
      age_days = if calculation == 'development'
        owner_ages[issue.id]
      else
        age_start = aging_start_time(issue, transitions_by_issue[issue.id], calculation)
        [(today - age_start.to_date).to_i, 0].max if age_start
      end
      next if age_days.nil?

      group_value, group_label = aging_group_value(issue, group_by)
      row = rows[[group_value, group_label]]
      bucket_key = aging_bucket_key(age_days)

      row[:total_open] += 1
      row[bucket_key] += 1 if bucket_key
      row[:stopped] += 1 if paused_status?(issue.status&.name)
      row[:overdue] += 1 if issue.due_date.present? && issue.due_date < today
      row[:priority_open] += 1 if priority_performance_ticket?(issue)
      row[:no_due_date] += 1 if issue.due_date.blank?
      row[:age_sum] += age_days
      row[:oldest_age] = [row[:oldest_age], age_days].max
      row[:issue_ids_by_scope][:total_open] << issue.id
      row[:issue_ids_by_scope][bucket_key] << issue.id if bucket_key
      row[:issue_ids_by_scope][:stopped] << issue.id if paused_status?(issue.status&.name)
      row[:issue_ids_by_scope][:overdue] << issue.id if issue.due_date.present? && issue.due_date < today
      row[:issue_ids_by_scope][:priority_open] << issue.id if priority_performance_ticket?(issue)
      row[:issue_ids_by_scope][:no_due_date] << issue.id if issue.due_date.blank?
    end

    report_rows = rows.values.map do |row|
      row[:avg_age] = row[:total_open].positive? ? row[:age_sum].to_f / row[:total_open] : 0.0
      row
    end

    totals = aging_risk_totals(report_rows)
    [sort_aging_risk_rows(report_rows), totals]
  end

  def aging_risk_issues
    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :author, :tracker, :priority, { custom_values: :custom_field }]
    ).reject { |issue| issue.status&.is_closed? || !TicketJourneyPerformance.aging_eligible?(issue.status&.name) }
  end

  def aging_calculation_param
    calculation = params[:aging_calculation].to_s
    AGING_CALCULATION_OPTIONS.key?(calculation) ? calculation : 'development'
  end

  def aging_start_time(issue, transitions, calculation)
    return unless TicketJourneyPerformance.aging_eligible?(issue.status&.name)
    case calculation
    when 'planning'
      return nil if first_todo_entry_time(transitions).present?

      issue.created_on
    when 'end_to_end'
      issue.created_on
    end
  end

  def ticket_owner_durations(issues, date, completed: false)
    return {} if issues.empty?

    statuses = IssueStatus.all.index_by { |status| status.id.to_s }
    ages = {}
    issues.each_slice(TicketJourneyPerformance::BATCH_SIZE) do |batch|
      history = TicketJourneyPerformance.history_for(batch.map(&:id), date, include_owner_tenure: true)
      values = TicketJourneyPerformance.batch_field_values(batch, field_ids: [TICKET_OWNER_CF_ID])
      logged_owners = TicketJourneyPeriodicTime.verified_logged_owners(batch, history, date)
      batch.each do |issue|
        next unless TicketJourneyPerformance.aging_eligible?(issue.status&.name)
        owner = values.fetch(issue.id).find { |value| value.custom_field.id == TICKET_OWNER_CF_ID }&.value.to_s
        next if owner.blank?

        closure = issue.closed_on.in_time_zone.to_date if completed
        timing = TicketJourneyPeriodicTime.completion_history({ owner_id: owner, delivered_at: closure, status_name: issue.status&.name },
          history.fetch(issue.id, []), statuses, date, logged_owner_ids: logged_owners[issue.id])
        todo_on = completed ? timing[:owner_todo_on] : timing[:current_owner_todo_on]
        ages[issue.id] = TicketJourneyPeriodicTime.calendar_duration(todo_on, closure || date)
      end
    end
    ages
  end

  def first_todo_entry_time(transitions)
    Array(transitions).find { |transition| status_role(transition[:to_status]) == :todo }&.dig(:changed_at)
  end

  def empty_aging_risk_row(group_by, group_value, group_label)
    {
      group_by: group_by,
      group_value: group_value,
      group: group_label,
      total_open: 0,
      bucket_0_7: 0,
      bucket_8_14: 0,
      bucket_15_30: 0,
      bucket_31_60: 0,
      bucket_60_plus: 0,
      stopped: 0,
      overdue: 0,
      priority_open: 0,
      no_due_date: 0,
      age_sum: 0,
      avg_age: 0.0,
      oldest_age: 0,
      issue_ids_by_scope: Hash.new { |hash, key| hash[key] = [] }
    }
  end

  def empty_aging_risk_totals
    {
      groups: 0,
      total_open: 0,
      bucket_0_7: 0,
      bucket_8_14: 0,
      bucket_15_30: 0,
      bucket_31_60: 0,
      bucket_60_plus: 0,
      stopped: 0,
      overdue: 0,
      priority_open: 0,
      no_due_date: 0,
      avg_age: nil,
      oldest_age: nil,
      issue_ids_by_scope: Hash.new { |hash, key| hash[key] = [] }
    }
  end

  def aging_risk_totals(rows)
    totals = empty_aging_risk_totals
    totals[:groups] = rows.size
    %i[total_open bucket_0_7 bucket_8_14 bucket_15_30 bucket_31_60 bucket_60_plus stopped overdue priority_open no_due_date].each do |key|
      totals[key] = rows.sum { |row| row[key].to_i }
    end

    age_sum = rows.sum { |row| row[:age_sum].to_i }
    totals[:avg_age] = totals[:total_open].positive? ? age_sum.to_f / totals[:total_open] : nil
    totals[:oldest_age] = rows.filter_map { |row| row[:oldest_age] }.max
    rows.each do |row|
      row[:issue_ids_by_scope].each do |scope, issue_ids|
        totals[:issue_ids_by_scope][scope].concat(issue_ids)
      end
    end
    totals[:issue_ids_by_scope].each_value(&:uniq!)
    totals
  end

  def aging_group_by_param
    group_by = params[:aging_group_by].to_s
    AGING_RISK_GROUP_OPTIONS.key?(group_by) ? group_by : 'owner'
  end

  def aging_group_value(issue, group_by)
    case group_by
    when 'tracker'
      [issue.tracker_id, issue.tracker&.name.presence || 'No Tracker']
    when 'status'
      [issue.status_id, issue.status&.name.presence || 'No Status']
    when 'priority'
      [issue.priority_id, issue.priority&.name.presence || 'No Priority']
    else
      ticket_owner_info(issue)
    end
  end

  def aging_bucket_key(age_days)
    AGING_BUCKETS.find do |bucket|
      age_days >= bucket[:min] && (bucket[:max].nil? || age_days <= bucket[:max])
    end&.dig(:key)
  end

  def sort_aging_risk_rows(rows)
    sort_key = params[:aging_sort].to_s
    return default_aging_risk_sort(rows) unless AGING_RISK_SORTABLE_FIELDS.include?(sort_key)

    if sort_key == 'group'
      sorted_rows = rows.sort_by { |row| [row[:group].to_s.downcase, -row[:total_open].to_i] }
      return aging_risk_sort_direction(sort_key) == 'desc' ? sorted_rows.reverse : sorted_rows
    end

    direction_factor = aging_risk_sort_direction(sort_key) == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        direction_factor * row[sort_key.to_sym].to_f,
        -row[:bucket_60_plus].to_i,
        -row[:bucket_31_60].to_i,
        -row[:overdue].to_i,
        -row[:total_open].to_i,
        row[:group].to_s.downcase
      ]
    end
  end

  def default_aging_risk_sort(rows)
    rows.sort_by do |row|
      [
        -row[:bucket_60_plus].to_i,
        -row[:bucket_31_60].to_i,
        -row[:overdue].to_i,
        -row[:stopped].to_i,
        -row[:total_open].to_i,
        row[:group].to_s.downcase
      ]
    end
  end

  def aging_risk_sort_direction(sort_key)
    requested_dir = params[:aging_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    sort_key == 'group' ? 'asc' : 'desc'
  end

  def compute_priority_risk_report
    return [[], [], empty_priority_risk_totals] unless @query&.valid?

    today = User.current.today
    issues = priority_risk_issues.select { |issue| priority_performance_ticket?(issue) }
    owner_ages = ticket_owner_durations(issues, today)
    rows = issues.map do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      due_date = issue.due_date
      age_days = owner_ages[issue.id]

      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        owner_value: owner_value,
        owner: owner_name,
        priority_id: issue.priority_id,
        priority: issue.priority&.name.presence || '-',
        status_id: issue.status_id,
        status: issue.status&.name.presence || '-',
        tracker_id: issue.tracker_id,
        tracker: issue.tracker&.name.presence || '-',
        impact_rating: bug_impact_rating(issue),
        related_page: bug_related_page_value(issue),
        due_date: due_date,
        age_days: age_days,
        overdue: due_date.present? && due_date < today,
        stopped: paused_status?(issue.status&.name),
        no_due_date: due_date.blank?
      }
    end

    owner_rows = priority_owner_rows(rows)
    totals = priority_risk_totals(rows, owner_rows)
    [sort_priority_risk_rows(rows), owner_rows, totals]
  end

  def priority_risk_issues
    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :tracker, :priority, { custom_values: :custom_field }]
    ).reject { |issue| issue.status&.is_closed? }
  end

  def priority_owner_rows(rows)
    grouped = rows.group_by { |row| [row[:owner_value], row[:owner]] }

    grouped.map do |(owner_value, owner_name), owner_issues|
      {
        owner_value: owner_value,
        owner: owner_name,
        total_open: owner_issues.size,
        overdue: owner_issues.count { |row| row[:overdue] },
        stopped: owner_issues.count { |row| row[:stopped] },
        no_due_date: owner_issues.count { |row| row[:no_due_date] },
        oldest_age: owner_issues.filter_map { |row| row[:age_days] }.max
      }
    end.sort_by { |row| [-row[:overdue].to_i, -row[:stopped].to_i, -row[:total_open].to_i, row[:owner].to_s.downcase] }
  end

  def priority_impact_page_rows(rows)
    rows.group_by { |row| [row[:impact_rating].to_i, row[:related_page].presence || 'Missing Related Page'] }
        .map do |(impact_rating, related_page), grouped_rows|
          issue_ids = grouped_rows.map { |row| row[:issue_id] }
          {
            impact_rating: impact_rating.positive? ? impact_rating : nil,
            related_page: related_page,
            count: grouped_rows.size,
            issue_ids: issue_ids,
            owners: grouped_rows.map { |row| row[:owner] }.compact.uniq.sort.join(', '),
            overdue: grouped_rows.count { |row| row[:overdue] },
            stopped: grouped_rows.count { |row| row[:stopped] },
            oldest_age: grouped_rows.filter_map { |row| row[:age_days] }.max
          }
        end.sort_by { |row| [-(row[:impact_rating] || 0), -row[:count].to_i, row[:related_page].to_s.downcase] }
  end

  def priority_risk_totals(rows, owner_rows)
    return empty_priority_risk_totals if rows.empty?
    ages = rows.filter_map { |row| row[:age_days] }

    {
      owners: owner_rows.size,
      total_open: rows.size,
      overdue: rows.count { |row| row[:overdue] },
      stopped: rows.count { |row| row[:stopped] },
      no_due_date: rows.count { |row| row[:no_due_date] },
      avg_age: ages.any? ? ages.sum.to_f / ages.size : nil,
      oldest_age: ages.max
    }
  end

  def empty_priority_risk_totals
    {
      owners: 0,
      total_open: 0,
      overdue: 0,
      stopped: 0,
      no_due_date: 0,
      avg_age: nil,
      oldest_age: nil
    }
  end

  def sort_priority_risk_rows(rows)
    sort_key = params[:priority_sort].to_s
    return default_priority_risk_sort(rows) unless PRIORITY_RISK_SORTABLE_FIELDS.include?(sort_key)

    direction = priority_risk_sort_direction(sort_key)
    if %w[issue subject owner priority status tracker due_date].include?(sort_key)
      sorted_rows = rows.sort_by do |row|
        [
          priority_risk_sort_comparable(row, sort_key),
          row[:overdue] ? -1 : 0,
          row[:stopped] ? -1 : 0,
          -row[:age_days].to_i,
          row[:issue_id].to_i
        ]
      end
      return direction == 'desc' ? sorted_rows.reverse : sorted_rows
    end

    direction_factor = direction == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        direction_factor * priority_risk_sort_numeric_value(row, sort_key),
        row[:overdue] ? -1 : 0,
        row[:stopped] ? -1 : 0,
        -row[:age_days].to_i,
        row[:issue_id].to_i
      ]
    end
  end

  def default_priority_risk_sort(rows)
    rows.sort_by do |row|
      [
        row[:due_date] || Date.new(9999, 12, 31),
        row[:overdue] ? -1 : 0,
        row[:stopped] ? -1 : 0,
        -row[:age_days].to_i,
        row[:owner].to_s.downcase,
        row[:issue_id].to_i
      ]
    end
  end

  def priority_risk_sort_comparable(row, sort_key)
    return row[:issue_id].to_i if sort_key == 'issue'
    return row[:due_date] || Date.new(9999, 12, 31) if sort_key == 'due_date'

    row[sort_key.to_sym].to_s.downcase
  end

  def priority_risk_sort_numeric_value(row, sort_key)
    case sort_key
    when 'overdue', 'stopped', 'no_due_date'
      row[sort_key.to_sym] ? 1 : 0
    else
      row[sort_key.to_sym].to_f
    end
  end

  def priority_risk_sort_direction(sort_key)
    requested_dir = params[:priority_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    %w[issue subject owner priority status tracker due_date].include?(sort_key) ? 'asc' : 'desc'
  end

  def compute_cycle_distribution_report(issues_data, group_by)
    completed_items = issues_data.filter_map do |item|
      cycle_hours = completed_cycle_time_hours(item)
      next unless cycle_hours

      _owner_value, owner_name = ticket_owner_info(item[:issue])
      item.merge(cycle_hours: cycle_hours, ticket_owner: owner_name)
    end

    rows = Hash.new do |hash, group_key|
      group_value, group_label = group_key
      hash[group_key] = empty_cycle_distribution_row(group_by, group_value, group_label)
    end

    completed_items.each do |item|
      group_value, group_label = cycle_distribution_group_value(item, group_by)
      row = rows[[group_value, group_label]]
      cycle_hours = item[:cycle_hours].to_f
      bucket_key = cycle_distribution_bucket_key(cycle_hours)

      row[:completed_count] += 1
      row[bucket_key] += 1 if bucket_key
      row[:issue_ids] << item[:issue].id
      row["#{bucket_key}_issue_ids".to_sym] << item[:issue].id if bucket_key
      row[:cycle_hours_sum] += cycle_hours

      next unless cycle_hours > row[:max_cycle_hours].to_f

      row[:max_cycle_hours] = cycle_hours
      row[:max_issue] = item[:issue]
    end

    row_values = rows.values.map do |row|
      row[:avg_cycle_hours] = row[:completed_count].positive? ? row[:cycle_hours_sum] / row[:completed_count] : 0.0
      row
    end

    totals = cycle_distribution_totals(row_values, completed_items)
    slowest_items = completed_items.sort_by { |item| [-item[:cycle_hours].to_f, item[:issue].id] }.first(20)

    [sort_cycle_distribution_rows(row_values), totals, slowest_items]
  end

  def cycle_distribution_group_by_param
    group_by = params[:cycle_group_by].to_s
    CYCLE_DISTRIBUTION_GROUP_OPTIONS.key?(group_by) ? group_by : 'family'
  end

  def cycle_distribution_group_value(item, group_by)
    issue = item[:issue]

    case group_by
    when 'owner'
      ticket_owner_info(issue)
    when 'tracker'
      [issue.tracker_id, issue.tracker&.name.presence || 'No Tracker']
    else
      family_key = item[:family_key]
      family_label = TRACKER_FAMILY_DEFINITIONS.fetch(family_key, { label: family_key.to_s.humanize })[:label]
      [family_key, family_label]
    end
  end

  def cycle_distribution_bucket_key(hours)
    CYCLE_DISTRIBUTION_BUCKETS.find do |bucket|
      hours >= bucket[:min_hours] && (bucket[:max_hours].nil? || hours < bucket[:max_hours])
    end&.dig(:key)
  end

  def empty_cycle_distribution_row(group_by, group_value, group_label)
    {
      group_by: group_by,
      group_value: group_value,
      group: group_label,
      completed_count: 0,
      bucket_0_2: 0,
      bucket_3_7: 0,
      bucket_8_14: 0,
      bucket_15_30: 0,
      bucket_30_plus: 0,
      issue_ids: [],
      bucket_0_2_issue_ids: [],
      bucket_3_7_issue_ids: [],
      bucket_8_14_issue_ids: [],
      bucket_15_30_issue_ids: [],
      bucket_30_plus_issue_ids: [],
      cycle_hours_sum: 0.0,
      avg_cycle_hours: 0.0,
      max_cycle_hours: 0.0,
      max_issue: nil
    }
  end

  def empty_cycle_distribution_totals
    {
      groups: 0,
      completed_count: 0,
      bucket_0_2: 0,
      bucket_3_7: 0,
      bucket_8_14: 0,
      bucket_15_30: 0,
      bucket_30_plus: 0,
      issue_ids: [],
      bucket_0_2_issue_ids: [],
      bucket_3_7_issue_ids: [],
      bucket_8_14_issue_ids: [],
      bucket_15_30_issue_ids: [],
      bucket_30_plus_issue_ids: [],
      avg_cycle_hours: 0.0,
      max_cycle_hours: 0.0,
      max_issue: nil
    }
  end

  def cycle_distribution_totals(rows, completed_items)
    totals = empty_cycle_distribution_totals
    totals[:groups] = rows.size

    %i[completed_count bucket_0_2 bucket_3_7 bucket_8_14 bucket_15_30 bucket_30_plus].each do |key|
      totals[key] = rows.sum { |row| row[key].to_i }
    end

    %i[issue_ids bucket_0_2_issue_ids bucket_3_7_issue_ids bucket_8_14_issue_ids bucket_15_30_issue_ids bucket_30_plus_issue_ids].each do |key|
      totals[key] = rows.flat_map { |row| Array(row[key]) }.uniq
    end

    cycle_hours_sum = completed_items.sum { |item| item[:cycle_hours].to_f }
    totals[:avg_cycle_hours] = totals[:completed_count].positive? ? cycle_hours_sum / totals[:completed_count] : 0.0

    max_item = completed_items.max_by { |item| item[:cycle_hours].to_f }
    totals[:max_cycle_hours] = max_item&.dig(:cycle_hours).to_f
    totals[:max_issue] = max_item&.dig(:issue)
    totals
  end

  def sort_cycle_distribution_rows(rows)
    sort_key = params[:cycle_sort].to_s
    return default_cycle_distribution_sort(rows) unless CYCLE_DISTRIBUTION_SORTABLE_FIELDS.include?(sort_key)

    if sort_key == 'group'
      sorted_rows = rows.sort_by { |row| [row[:group].to_s.downcase, -row[:completed_count].to_i] }
      return cycle_distribution_sort_direction(sort_key) == 'desc' ? sorted_rows.reverse : sorted_rows
    end

    direction_factor = cycle_distribution_sort_direction(sort_key) == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        direction_factor * row[sort_key.to_sym].to_f,
        -row[:completed_count].to_i,
        -row[:avg_cycle_hours].to_f,
        row[:group].to_s.downcase
      ]
    end
  end

  def default_cycle_distribution_sort(rows)
    rows.sort_by { |row| [-row[:completed_count].to_i, -row[:avg_cycle_hours].to_f, row[:group].to_s.downcase] }
  end

  def cycle_distribution_sort_direction(sort_key)
    requested_dir = params[:cycle_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    sort_key == 'group' ? 'asc' : 'desc'
  end

  def sort_owner_workload_rows(rows)
    sort_key = params[:workload_sort].to_s
    return rows.sort_by { |row| [-row[:total_open], -row[:stopped], -row[:overdue], row[:owner].to_s.downcase] } unless OWNER_WORKLOAD_SORTABLE_FIELDS.include?(sort_key)

    if sort_key == 'owner'
      sorted_rows = rows.sort_by { |row| [row[:owner].to_s.downcase, -row[:total_open].to_i] }
      return owner_workload_sort_direction(sort_key) == 'desc' ? sorted_rows.reverse : sorted_rows
    end

    direction_factor = owner_workload_sort_direction(sort_key) == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        owner_workload_sort_value(row, sort_key, direction_factor),
        -row[:total_open].to_i,
        row[:owner].to_s.downcase
      ]
    end
  end

  def owner_workload_sort_value(row, sort_key, direction_factor)
    direction_factor * row[sort_key.to_sym].to_f
  end

  def owner_workload_sort_direction(sort_key)
    requested_dir = params[:workload_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    sort_key == 'owner' ? 'asc' : 'desc'
  end

  def technical_health_block(issues)
    {
      title: 'Open Technical Tickets',
      note: 'Open Bug, Change Request / Improvement, and Feature tickets.',
      total: issues.size,
      issue_ids: issues.map(&:id),
      rows: [
        health_metric('Backlog', issues.select { |issue| status_role(issue.status&.name) == :new }, issues.size),
        health_metric('Under Work', issues.select { |issue| active_work_status?(issue.status&.name) }, issues.size),
        health_metric('Stopped', issues.select { |issue| paused_status?(issue.status&.name) }, issues.size),
        health_metric('Ongoing', issues.select { |issue| status_role(issue.status&.name) == :ongoing }, issues.size)
      ]
    }
  end

  def planned_health_block(issues)
    {
      title: 'Open Planned Tickets Health',
      note: 'Open active non-container tickets; checks missing owner, start date, due date, and PM estimation.',
      total: issues.size,
      issue_ids: issues.map(&:id),
      rows: [
        health_metric('Without Owner', issues.select { |issue| ticket_owner_info(issue).first.blank? }, issues.size),
        health_metric('Without Start Date', issues.select { |issue| issue.start_date.blank? }, issues.size),
        health_metric('Without Due Date', issues.select { |issue| issue.due_date.blank? }, issues.size),
        health_metric('Without PM Estimation', issues.select { |issue| issue.estimated_hours.blank? || issue.estimated_hours.to_f <= 0 }, issues.size)
      ]
    }
  end

  def task_health_block(issues)
    {
      title: 'Open Tasks (Business Jobs)',
      note: 'Open Task / Task (Business Jobs) tickets. Stopped means Pending or On-Hold.',
      total: issues.size,
      issue_ids: issues.map(&:id),
      rows: [
        health_metric('To Do Tasks', issues.select { |issue| %i[new todo].include?(status_role(issue.status&.name)) }, issues.size),
        health_metric('Under Work Tasks', issues.select { |issue| active_work_status?(issue.status&.name) }, issues.size),
        health_metric('Stopped Tasks', issues.select { |issue| paused_status?(issue.status&.name) }, issues.size),
        health_metric('Ongoing Tasks', issues.select { |issue| status_role(issue.status&.name) == :ongoing }, issues.size)
      ]
    }
  end

  def milestone_health_block(issues)
    {
      title: 'Open Milestones',
      note: 'Open Milestone / Milestones tracker tickets. Stopped means Pending or On-Hold.',
      total: issues.size,
      issue_ids: issues.map(&:id),
      rows: [
        health_metric('To-Do Milestones', issues.select { |issue| %i[new todo].include?(status_role(issue.status&.name)) }, issues.size),
        health_metric('In-Progress Milestones', issues.select { |issue| active_work_status?(issue.status&.name) }, issues.size),
        health_metric('Stopped Milestones', issues.select { |issue| paused_status?(issue.status&.name) }, issues.size)
      ]
    }
  end

  def health_metric(label, issues, total)
    issue_ids = Array(issues).map(&:id)
    count = issue_ids.size

    {
      label: label,
      count: count,
      percent: total.to_i.positive? ? (count.to_f / total.to_f) : 0.0,
      issue_ids: issue_ids
    }
  end

  def planned_work_issue?(issue)
    return false if container_tracker?(issue.tracker&.name)

    active_work_status?(issue.status&.name)
  end

  def active_work_status?(status_name)
    PROJECT_HEALTH_ACTIVE_STATUS_ROLES.include?(status_role(status_name))
  end

  def paused_status?(status_name)
    %i[pending on_hold].include?(status_role(status_name))
  end

  def technical_tracker?(tracker_name)
    TRACKER_FAMILY_DEFINITIONS.fetch(:internal).fetch(:tracker_names).include?(tracker_name.to_s)
  end

  def task_tracker?(tracker_name)
    TRACKER_FAMILY_DEFINITIONS.fetch(:task).fetch(:tracker_names).include?(tracker_name.to_s)
  end

  def container_tracker?(tracker_name)
    TRACKER_FAMILY_DEFINITIONS.fetch(:container).fetch(:tracker_names).include?(tracker_name.to_s)
  end

  def milestone_tracker?(tracker_name)
    %w[Milestone Milestones].include?(tracker_name.to_s)
  end

  def compute_release_readiness_report
    today = User.current.today
    issues = release_readiness_issues
    open_issues = issues.reject { |issue| issue.status&.is_closed? }
    versions = release_readiness_versions
    issues_by_version_id = issues.select(&:fixed_version_id).group_by(&:fixed_version_id)

    rows = versions.filter_map do |version|
      version_issues = issues_by_version_id.delete(version.id) || []
      next if version_issues.empty? && version.status.to_s == 'closed'

      release_readiness_row(version, version_issues, today)
    end

    rows += issues_by_version_id.filter_map do |version_id, version_issues|
      version = version_issues.first&.fixed_version
      version ? release_readiness_row(version, version_issues, today) : nil
    end

    rows = sort_release_readiness_rows(rows)
    no_target_open = open_issues.count { |issue| issue.fixed_version_id.blank? }

    {
      report_date: today,
      project_count: project_and_subproject_ids.size,
      versions: rows.size,
      total_assigned: rows.sum { |row| row[:total] },
      open_assigned: rows.sum { |row| row[:open] },
      ready_versions: rows.count { |row| row[:total].positive? && row[:open].zero? },
      at_risk_versions: rows.count { |row| row[:risk] == :red },
      no_target_open: no_target_open,
      rows: rows
    }
  end

  def release_readiness_issues
    return [] unless @query&.valid?

    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :fixed_version, :priority, { custom_values: :custom_field }]
    )
  end

  def release_readiness_versions
    Version.includes(:project)
           .where(project_id: project_and_subproject_ids)
           .order(:effective_date, :name)
           .to_a
  end

  def release_readiness_row(version, issues, today)
    open_issues = issues.reject { |issue| issue.status&.is_closed? }
    closed_count = issues.size - open_issues.size
    done_percent = issues.any? ? (closed_count.to_f / issues.size.to_f) : 0.0
    past_release_date = version.effective_date.present? && version.effective_date < today
    due_soon = version.effective_date.present? && version.effective_date >= today && version.effective_date <= today + 14
    overdue_open = open_issues.count { |issue| issue.due_date.present? && issue.due_date < today }

    {
      id: version.id,
      name: version.name,
      project: version.project&.name,
      status: version.status.to_s.presence || '-',
      due_date: version.effective_date,
      total: issues.size,
      open: open_issues.size,
      done: closed_count,
      done_percent: done_percent,
      stopped: open_issues.count { |issue| paused_status?(issue.status&.name) },
      overdue: overdue_open,
      no_owner: open_issues.count { |issue| ticket_owner_info(issue).first.blank? },
      no_due_date: open_issues.count { |issue| issue.due_date.blank? },
      priority_open: open_issues.count { |issue| priority_performance_ticket?(issue) },
      past_release_date: past_release_date,
      due_soon: due_soon,
      risk: release_readiness_risk(open_issues.size, past_release_date, due_soon, overdue_open)
    }
  end

  def release_readiness_risk(open_count, past_release_date, due_soon, overdue_open)
    return :green if open_count.zero?
    return :red if past_release_date || overdue_open.positive?
    return :amber if due_soon

    :neutral
  end

  def sort_release_readiness_rows(rows)
    sort_key = params[:release_sort].to_s
    return default_release_readiness_sort(rows) unless RELEASE_READINESS_SORTABLE_FIELDS.include?(sort_key)

    direction = release_readiness_sort_direction(sort_key)
    if %w[name project status due_date].include?(sort_key)
      sorted = rows.sort_by do |row|
        [
          release_readiness_sort_comparable(row, sort_key),
          row[:due_date] || Date.new(9999, 12, 31),
          -row[:open].to_i,
          row[:name].to_s.downcase
        ]
      end
      return direction == 'desc' ? sorted.reverse : sorted
    end

    direction_factor = direction == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        release_readiness_sort_value(row, sort_key, direction_factor),
        row[:due_date] || Date.new(9999, 12, 31),
        -row[:open].to_i,
        row[:name].to_s.downcase
      ]
    end
  end

  def default_release_readiness_sort(rows)
    rows.sort_by { |row| [row[:status] == 'closed' ? 1 : 0, row[:due_date] || Date.new(9999, 12, 31), -row[:open], row[:name].to_s.downcase] }
  end

  def release_readiness_sort_comparable(row, sort_key)
    return row[:due_date] || Date.new(9999, 12, 31) if sort_key == 'due_date'

    row[sort_key.to_sym].to_s.downcase
  end

  def release_readiness_sort_value(row, sort_key, direction_factor)
    case sort_key
    when 'risk'
      direction_factor * release_readiness_risk_sort_weight(row[:risk])
    else
      direction_factor * row[sort_key.to_sym].to_f
    end
  end

  def release_readiness_risk_sort_weight(risk)
    { red: 3, amber: 2, neutral: 1, green: 0 }.fetch(risk.to_sym, 0)
  end

  def release_readiness_sort_direction(sort_key)
    requested_dir = params[:release_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    %w[name project status due_date].include?(sort_key) ? 'asc' : 'desc'
  end

  def data_quality_stale_days_param
    days = params[:stale_days].to_i
    days.positive? ? days : DATA_QUALITY_DEFAULT_STALE_DAYS
  end

  def include_locked_owner_users_param
    params[:include_locked_users].to_s == '1'
  end

  def compute_data_quality_report
    return empty_data_quality_report unless @query&.valid?

    today = User.current.today
    issue_rows = data_quality_issues.map { |issue| data_quality_issue_row(issue, today) }
    logged_issue_ids = data_quality_logged_issue_ids(issue_rows.map { |row| row[:issue_id] })
    issue_rows.each do |row|
      row[:has_time_log] = logged_issue_ids.include?(row[:issue_id])
    end
    totals = data_quality_totals(issue_rows)
    project_rows = issue_rows.group_by { |row| row[:project_id] }.map do |_project_id, rows|
      data_quality_project_row(rows, totals)
    end

    {
      report_date: today,
      stale_days: @data_quality_stale_days,
      totals: totals,
      project_rows: sort_data_quality_rows(project_rows),
      field_rows: data_quality_field_rows(totals, issue_rows),
      stale_rows: issue_rows.select { |row| row[:without_updates] }.sort_by { |row| [-row[:days_since_update].to_i, row[:project_name].to_s.downcase, row[:issue_id].to_i] }.first(150),
      missing_time_log_rows: issue_rows.reject { |row| row[:has_time_log] }.sort_by { |row| [row[:project_name].to_s.downcase, row[:owner].to_s.downcase, row[:issue_id].to_i] }.first(150),
      missing_rows: issue_rows.select { |row| row[:missing_fields].any? }.sort_by { |row| [-row[:missing_fields].size, -row[:days_since_update].to_i, row[:project_name].to_s.downcase, row[:issue_id].to_i] }.first(150)
    }
  end

  def data_quality_issues
    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:project, :status, :tracker, :priority, :fixed_version, { custom_values: :custom_field }]
    )
  end

  def status_snapshot_time_param
    raw_value = params[:snapshot_at].to_s.strip
    default_time = status_snapshot_default_time
    return default_time if raw_value.blank?

    parsed = status_snapshot_user_time_zone.parse(raw_value)
    return default_time unless parsed

    raw_value.match?(/\A\d{4}-\d{2}-\d{2}\z/) ? parsed.end_of_day : parsed
  rescue StandardError
    default_time
  end

  def status_snapshot_default_time
    today = User.current.today
    status_snapshot_user_time_zone.local(today.year, today.month, today.day, 23, 59, 59)
  end

  def status_snapshot_input_value(time)
    time.in_time_zone(status_snapshot_user_time_zone).strftime('%Y-%m-%dT%H:%M')
  end

  def status_snapshot_user_time_zone
    user_zone = User.current.time_zone if User.current.respond_to?(:time_zone)
    return user_zone if user_zone.respond_to?(:parse)

    ActiveSupport::TimeZone[user_zone.to_s] || Time.zone
  end

  def compute_status_snapshot_report(snapshot_time)
    return empty_status_snapshot_report(snapshot_time) unless @query&.valid?

    issues = status_snapshot_issues(snapshot_time)
    return empty_status_snapshot_report(snapshot_time) if issues.empty?

    issue_ids = issues.map(&:id)
    status_changes = load_attribute_changes(issue_ids, 'status_id')
    status_names = IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)

    rows = issues.map do |issue|
      status_id = historical_attribute_value(issue.status_id, status_changes[issue.id], snapshot_time)
      status_name = status_names[status_id.to_s] || issue.status&.name || '-'
      current_owner_value, = ticket_owner_info(issue)
      owner_value = current_owner_value
      owner_name = ticket_owner_display_name(owner_value)

      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        project_name: issue.project&.name || '-',
        tracker: issue.tracker&.name || '-',
        priority: issue.priority&.name || '-',
        current_status: issue.status&.name || '-',
        snapshot_status: status_name,
        status_role: status_role(status_name),
        owner_value: owner_value,
        owner: owner_name,
        updated_on: issue.updated_on
      }
    end

    status_rows = build_status_snapshot_status_rows(rows)
    owner_rows = build_status_snapshot_owner_rows(rows, status_rows.map { |row| row[:status] })

    {
      snapshot_at: snapshot_time,
      rows: rows,
      status_rows: status_rows,
      owner_rows: owner_rows,
      totals: {
        issues: rows.size,
        owners: owner_rows.size,
        statuses: status_rows.count { |row| row[:count].positive? }
      }
    }
  end

  def empty_status_snapshot_report(snapshot_time)
    {
      snapshot_at: snapshot_time,
      rows: [],
      status_rows: [],
      owner_rows: [],
      totals: {
        issues: 0,
        owners: 0,
        statuses: 0
      }
    }
  end

  def status_snapshot_issues(snapshot_time)
    dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:project, :status, :tracker, :priority, { custom_values: :custom_field }]
    ).select { |issue| issue.created_on.blank? || issue.created_on <= snapshot_time }
  end

  def build_status_snapshot_status_rows(rows)
    total = rows.size.to_f
    grouped = rows.group_by { |row| row[:snapshot_status] }

    grouped.map do |status, status_rows|
      {
        status: status,
        role: status_role(status),
        count: status_rows.size,
        percent: total.positive? ? status_rows.size / total : 0.0
      }
    end.sort_by { |row| [status_sort_index(row[:status]), row[:status].to_s.downcase] }
  end

  def build_status_snapshot_owner_rows(rows, ordered_statuses)
    rows.group_by { |row| row[:owner] }.map do |owner, owner_rows|
      status_counts = ordered_statuses.each_with_object({}) do |status, counts|
        counts[status] = owner_rows.count { |row| row[:snapshot_status] == status }
      end

      {
        owner: owner,
        total: owner_rows.size,
        status_counts: status_counts,
        issues_by_status: owner_rows.group_by { |row| row[:snapshot_status] },
        rows: owner_rows.sort_by { |row| [status_sort_index(row[:snapshot_status]), row[:issue_id].to_i] }
      }
    end.sort_by { |row| [-row[:total].to_i, row[:owner].to_s.downcase] }
  end

  def status_sort_index(status_name)
    FLOW_STATUS_ORDER.index(status_name.to_s) || FLOW_STATUS_ORDER.size
  end

  def data_quality_logged_issue_ids(issue_ids)
    return [] if issue_ids.empty?

    TimeEntry.where(issue_id: issue_ids).distinct.pluck(:issue_id).map(&:to_i)
  end

  def data_quality_issue_row(issue, today)
    owner_value, owner_name = ticket_owner_info(issue)
    original_sprint = issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence
    technical_ticket = technical_tracker?(issue.tracker&.name)
    days_since_update = issue.updated_on.present? ? [(today - issue.updated_on.to_date).to_i, 0].max : nil
    missing_fields = []
    missing_fields << 'Ticket Owner' if owner_value.blank?
    missing_fields << 'Start Date' if issue.start_date.blank?
    missing_fields << 'Due Date' if issue.due_date.blank?
    missing_fields << 'PM Estimation' if issue.estimated_hours.blank? || issue.estimated_hours.to_f <= 0
    missing_fields << 'Priority' if issue.priority_id.blank?
    missing_fields << 'Original Sprint (Technical Ticket)' if technical_ticket && original_sprint.blank?

    without_updates = days_since_update.present? && days_since_update >= @data_quality_stale_days

    {
      issue: issue,
      issue_id: issue.id,
      project: issue.project,
      project_id: issue.project_id,
      project_name: issue.project&.name || '-',
      subject: issue.subject,
      owner_value: owner_value,
      owner: owner_name,
      status: issue.status&.name || '-',
      priority: issue.priority&.name || '-',
      tracker: issue.tracker&.name || '-',
      technical_ticket: technical_ticket,
      sprint: original_sprint || issue.fixed_version&.name || '-',
      updated_on: issue.updated_on,
      days_since_update: days_since_update,
      missing_fields: missing_fields,
      missing_owner: owner_value.blank?,
      missing_start_date: issue.start_date.blank?,
      missing_due_date: issue.due_date.blank?,
      missing_estimation: issue.estimated_hours.blank? || issue.estimated_hours.to_f <= 0,
      missing_priority: issue.priority_id.blank?,
      missing_sprint: technical_ticket && original_sprint.blank?,
      missing_required: missing_fields.any?,
      without_updates: without_updates,
      has_time_log: false,
      risk: data_quality_issue_risk(missing_fields.size, without_updates)
    }
  end

  def data_quality_issue_risk(missing_count, without_updates)
    return 'Risk' if missing_count >= 3 || (without_updates && missing_count.positive?)
    return 'Watch' if missing_count.positive? || without_updates

    'Good'
  end

  def data_quality_totals(issue_rows)
    total_active = issue_rows.size
    totals = {
      total_active: total_active,
      missing_required: issue_rows.count { |row| row[:missing_required] },
      tickets_without_updates: issue_rows.count { |row| row[:without_updates] },
      missing_owner: issue_rows.count { |row| row[:missing_owner] },
      missing_start_date: issue_rows.count { |row| row[:missing_start_date] },
      missing_due_date: issue_rows.count { |row| row[:missing_due_date] },
      missing_estimation: issue_rows.count { |row| row[:missing_estimation] },
      missing_priority: issue_rows.count { |row| row[:missing_priority] },
      missing_sprint: issue_rows.count { |row| row[:missing_sprint] },
      time_logging_complete: issue_rows.count { |row| row[:has_time_log] },
      missing_time_logging: issue_rows.count { |row| !row[:has_time_log] },
      new_status: issue_rows.count { |row| row[:status].to_s.casecmp('New').zero? }
    }

    %i[
      total_active
      missing_required
      tickets_without_updates
      missing_owner
      missing_start_date
      missing_due_date
      missing_estimation
      missing_priority
      missing_sprint
      time_logging_complete
      missing_time_logging
      new_status
    ].each do |scope|
      totals["#{scope}_issue_ids".to_sym] = data_quality_issue_ids(issue_rows, scope)
    end

    totals[:missing_required_percent] = ratio(totals[:missing_required], total_active)
    totals[:tickets_without_updates_percent] = ratio(totals[:tickets_without_updates], total_active)
    totals[:missing_owner_percent] = ratio(totals[:missing_owner], total_active)
    totals[:missing_start_date_percent] = ratio(totals[:missing_start_date], total_active)
    totals[:missing_due_date_percent] = ratio(totals[:missing_due_date], total_active)
    totals[:missing_estimation_percent] = ratio(totals[:missing_estimation], total_active)
    totals[:missing_priority_percent] = ratio(totals[:missing_priority], total_active)
    totals[:missing_sprint_percent] = ratio(totals[:missing_sprint], total_active)
    totals[:time_logging_completeness_percent] = ratio(totals[:time_logging_complete], total_active)
    totals[:missing_time_logging_percent] = ratio(totals[:missing_time_logging], total_active)
    totals[:new_status_percent] = ratio(totals[:new_status], total_active)
    totals
  end

  def data_quality_project_row(rows, totals)
    total_active = rows.size
    missing_required = rows.count { |row| row[:missing_required] }
    tickets_without_updates = rows.count { |row| row[:without_updates] }
    missing_required_percent = ratio(missing_required, total_active)
    no_update_percent = ratio(tickets_without_updates, total_active)
    time_logging_complete = rows.count { |row| row[:has_time_log] }
    reliability_status, reliability_rank = data_quality_reliability_status(missing_required_percent, no_update_percent)

    {
      project: rows.first[:project],
      project_id: rows.first[:project_id],
      project_name: rows.first[:project_name],
      total_active: total_active,
      total_active_percent: ratio(total_active, totals[:total_active]),
      missing_required: missing_required,
      missing_required_percent: missing_required_percent,
      tickets_without_updates: tickets_without_updates,
      no_update_percent: no_update_percent,
      missing_owner: rows.count { |row| row[:missing_owner] },
      missing_owner_percent: ratio(rows.count { |row| row[:missing_owner] }, total_active),
      missing_start_date: rows.count { |row| row[:missing_start_date] },
      missing_start_date_percent: ratio(rows.count { |row| row[:missing_start_date] }, total_active),
      missing_due_date: rows.count { |row| row[:missing_due_date] },
      missing_due_date_percent: ratio(rows.count { |row| row[:missing_due_date] }, total_active),
      missing_estimation: rows.count { |row| row[:missing_estimation] },
      missing_estimation_percent: ratio(rows.count { |row| row[:missing_estimation] }, total_active),
      missing_sprint: rows.count { |row| row[:missing_sprint] },
      missing_sprint_percent: ratio(rows.count { |row| row[:missing_sprint] }, total_active),
      total_active_issue_ids: data_quality_issue_ids(rows, :total_active),
      missing_required_issue_ids: data_quality_issue_ids(rows, :missing_required),
      tickets_without_updates_issue_ids: data_quality_issue_ids(rows, :tickets_without_updates),
      missing_owner_issue_ids: data_quality_issue_ids(rows, :missing_owner),
      missing_start_date_issue_ids: data_quality_issue_ids(rows, :missing_start_date),
      missing_due_date_issue_ids: data_quality_issue_ids(rows, :missing_due_date),
      missing_estimation_issue_ids: data_quality_issue_ids(rows, :missing_estimation),
      missing_sprint_issue_ids: data_quality_issue_ids(rows, :missing_sprint),
      time_logging_complete_issue_ids: data_quality_issue_ids(rows, :time_logging_complete),
      missing_time_logging_issue_ids: data_quality_issue_ids(rows, :missing_time_logging),
      time_logging_complete: time_logging_complete,
      missing_time_logging: total_active - time_logging_complete,
      time_logging_completeness_percent: ratio(time_logging_complete, total_active),
      missing_time_logging_percent: ratio(total_active - time_logging_complete, total_active),
      reliability_status: reliability_status,
      reliability_rank: reliability_rank
    }
  end

  def data_quality_reliability_status(missing_required_percent, no_update_percent)
    worst_percent = [missing_required_percent, no_update_percent].max
    return ['Good', 0] if worst_percent <= 0.05
    return ['Watch', 1] if worst_percent <= 0.15

    ['Risk', 2]
  end

  def data_quality_field_rows(totals, issue_rows = [])
    [
      { key: :missing_owner, label: 'Missing Owner', scope: :missing_owner },
      { key: :missing_start_date, label: 'Missing Start Date', scope: :missing_start_date },
      { key: :missing_due_date, label: 'Missing Due Date', scope: :missing_due_date },
      { key: :missing_estimation, label: 'Missing PM Estimation', scope: :missing_estimation },
      { key: :missing_priority, label: 'Missing Priority', scope: :missing_priority },
      { key: :missing_sprint, label: 'Missing Original Sprint (Technical Tickets)', scope: :missing_sprint },
      { key: :tickets_without_updates, label: "No Update #{@data_quality_stale_days}d+", scope: :no_update }
    ].map do |field|
      field.merge(
        count: totals[field[:key]].to_i,
        percent: ratio(totals[field[:key]].to_i, totals[:total_active]),
        issue_ids: data_quality_issue_ids(issue_rows, field[:scope])
      )
    end
  end

  def data_quality_issue_ids(rows, scope)
    rows.select { |row| data_quality_row_matches_scope?(row, scope) }.map { |row| row[:issue_id].to_i }.reject(&:zero?)
  end

  def data_quality_row_matches_scope?(row, scope)
    case scope.to_sym
    when :total_active
      true
    when :missing_required
      row[:missing_required]
    when :tickets_without_updates
      row[:without_updates]
    when :missing_owner
      row[:missing_owner]
    when :missing_start_date
      row[:missing_start_date]
    when :missing_due_date
      row[:missing_due_date]
    when :missing_estimation
      row[:missing_estimation]
    when :missing_priority
      row[:missing_priority]
    when :missing_sprint
      row[:missing_sprint]
    when :time_logging_complete
      row[:has_time_log]
    when :missing_time_logging
      !row[:has_time_log]
    when :new_status
      row[:status].to_s.casecmp('New').zero?
    when :no_update
      row[:without_updates]
    else
      false
    end
  end

  def sort_data_quality_rows(rows)
    sort_key = params[:data_sort].to_s
    return rows.sort_by { |row| [-row[:reliability_rank].to_i, -row[:missing_required_percent].to_f, -row[:no_update_percent].to_f, -row[:total_active].to_i, row[:project_name].to_s.downcase] } unless DATA_QUALITY_SORTABLE_FIELDS.include?(sort_key)

    direction = data_quality_sort_direction(sort_key)
    if sort_key == 'project'
      sorted = rows.sort_by { |row| row[:project_name].to_s.downcase }
      return direction == 'desc' ? sorted.reverse : sorted
    end

    direction_factor = direction == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        direction_factor * row[sort_key.to_sym].to_f,
        -row[:missing_required_percent].to_f,
        row[:project_name].to_s.downcase
      ]
    end
  end

  def data_quality_sort_direction(sort_key)
    requested_dir = params[:data_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    sort_key == 'project' ? 'asc' : 'desc'
  end

  def empty_data_quality_report
    totals = data_quality_totals([])
    {
      report_date: User.current.today,
      stale_days: @data_quality_stale_days || DATA_QUALITY_DEFAULT_STALE_DAYS,
      totals: totals,
      project_rows: [],
      field_rows: data_quality_field_rows(totals),
      stale_rows: [],
      missing_time_log_rows: [],
      missing_rows: []
    }
  end

  def compute_original_sprint_report
    return empty_original_sprint_report unless @query&.valid?

    issues = data_quality_issues.select { |issue| technical_tracker?(issue.tracker&.name) }
    rows = issues.map do |issue|
      owner_value, owner_name = ticket_owner_info(issue)
      original_sprint = issue.custom_value_for(TICKET_ORIGINAL_SPRINT_CF_ID)&.value.presence

      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        project: issue.project,
        project_name: issue.project&.name || '-',
        tracker: issue.tracker&.name || '-',
        status: issue.status&.name || '-',
        owner_value: owner_value,
        owner: owner_name,
        original_sprint: original_sprint,
        missing_sprint: original_sprint.blank?
      }
    end

    total = rows.size
    missing_rows = rows.select { |row| row[:missing_sprint] }
    with_rows = rows.reject { |row| row[:missing_sprint] }
    group_rows =
      rows.group_by { |row| row[:original_sprint].presence || 'Missing Original Sprint' }
          .map do |sprint, sprint_rows|
            {
              original_sprint: sprint,
              count: sprint_rows.size,
              percent: ratio(sprint_rows.size, total),
              issue_ids: sprint_rows.map { |row| row[:issue_id] },
              missing: sprint == 'Missing Original Sprint'
            }
          end
          .sort_by { |row| [row[:missing] ? 0 : 1, -row[:count], row[:original_sprint].to_s.downcase] }

    {
      total_technical: total,
      with_original_sprint: with_rows.size,
      missing_original_sprint: missing_rows.size,
      completion_percent: ratio(with_rows.size, total),
      missing_issue_ids: missing_rows.map { |row| row[:issue_id] },
      with_issue_ids: with_rows.map { |row| row[:issue_id] },
      all_issue_ids: rows.map { |row| row[:issue_id] },
      group_rows: group_rows,
      missing_rows: missing_rows.sort_by { |row| [row[:project_name].to_s.downcase, row[:issue_id].to_i] }
    }
  end

  def empty_original_sprint_report
    {
      total_technical: 0,
      with_original_sprint: 0,
      missing_original_sprint: 0,
      completion_percent: 0.0,
      missing_issue_ids: [],
      with_issue_ids: [],
      all_issue_ids: [],
      group_rows: [],
      missing_rows: []
    }
  end

  def bug_analysis_period_dates
    start_date = parse_report_date(params[:bug_start_date]) || (User.current.today - 13)
    end_date = parse_report_date(params[:bug_end_date]) || User.current.today

    start_date, end_date = end_date, start_date if start_date > end_date
    [start_date, end_date]
  end

  def compute_bug_analysis_report(start_date, end_date, use_query: true)
    bugs =
      if use_query && @query&.valid?
        dashboard_query_issues(
          order: "#{Issue.table_name}.id ASC",
          include: [:status, :tracker, :priority, { custom_values: :custom_field }]
        ).select { |issue| issue.tracker&.name == 'Bug' }
      elsif !use_query
        Issue.visible(User.current).includes(:status, :tracker, :priority, { custom_values: :custom_field })
             .where(project_id: project_and_subproject_ids)
             .joins(:tracker)
             .where(trackers: { name: 'Bug' })
      else
        []
      end

    bug_list = bugs.to_a
    return [[], empty_bug_analysis_totals, [], [], [], empty_bug_closed_analysis_report] if bug_list.empty?

    issue_ids = bug_list.map(&:id)
    status_changes = load_attribute_changes(issue_ids, 'status_id')
    closed_status_ids = bug_terminal_status_ids
    period_start = start_date.beginning_of_day
    period_end = end_date.end_of_day
    require 'set'
    closed_at_by_issue = bug_closed_at_by_issue(issue_ids, closed_status_ids, period_start, period_end)
    closed_issue_ids = Set.new(closed_at_by_issue.keys)

    rows = Hash.new do |hash, reason|
      hash[reason] = {
        reason: reason,
        beginning: 0,
        found: 0,
        closed: 0,
        remaining: 0,
        impact_sum: 0,
        impact_count: 0
      }
    end
    total_issue_ids = {
      beginning: [],
      found: [],
      closed: [],
      remaining: [],
      impact: [],
      critical_open: [],
      escaped: []
    }

    bug_list.each do |issue|
      reason = issue.custom_value_for(BUG_SOURCE_CF_ID)&.value.presence || 'No Bug Source'
      row = rows[reason]
      impact_rating = issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i

      remaining_at_period_end = issue.created_on <= period_end && !historically_closed?(issue, status_changes[issue.id], period_end, closed_status_ids)

      if issue.created_on <= period_start && !historically_closed?(issue, status_changes[issue.id], period_start, closed_status_ids)
        row[:beginning] += 1
        total_issue_ids[:beginning] << issue.id
      end
      if issue.created_on >= period_start && issue.created_on <= period_end
        row[:found] += 1
        total_issue_ids[:found] << issue.id
      end
      if closed_issue_ids.include?(issue.id)
        row[:closed] += 1
        total_issue_ids[:closed] << issue.id
      end
      if remaining_at_period_end
        row[:remaining] += 1
        total_issue_ids[:remaining] << issue.id
      end
      if remaining_at_period_end && impact_rating.positive?
        row[:impact_sum] += impact_rating
        row[:impact_count] += 1
        total_issue_ids[:impact] << issue.id
      end
    end

    totals = {
      beginning: rows.values.sum { |row| row[:beginning] },
      found: rows.values.sum { |row| row[:found] },
      closed: rows.values.sum { |row| row[:closed] },
      remaining: rows.values.sum { |row| row[:remaining] },
      impact_sum: rows.values.sum { |row| row[:impact_sum] },
      impact_count: rows.values.sum { |row| row[:impact_count] }
    }
    totals[:change_percent] = bug_start_end_change(totals[:beginning], totals[:remaining])
    totals[:impact_average] = totals[:impact_count].positive? ? totals[:impact_sum].to_f / totals[:impact_count] : 0.0
    totals[:critical_open] = bug_list.count do |issue|
      impact = issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i
      remaining = issue.created_on <= period_end && !historically_closed?(issue, status_changes[issue.id], period_end, closed_status_ids)
      critical = remaining && (impact >= 3 || priority_performance_ticket?(issue))
      total_issue_ids[:critical_open] << issue.id if critical
      critical
    end
    totals[:escaped] = bug_list.count do |issue|
      escaped = issue.created_on >= period_start && issue.created_on <= period_end && bug_leakage_source?(issue)
      total_issue_ids[:escaped] << issue.id if escaped
      escaped
    end
    totals[:leakage_percent] = ratio(totals[:escaped], totals[:found])
    total_issue_ids.each do |scope, ids|
      totals["#{scope}_issue_ids".to_sym] = ids.uniq
    end

    report_rows = rows.values.map do |row|
      row.merge(
        beginning_percent: ratio(row[:beginning], totals[:beginning]),
        found_percent: ratio(row[:found], totals[:found]),
        closed_percent: ratio(row[:closed], totals[:closed]),
        remaining_percent: ratio(row[:remaining], totals[:remaining]),
        change_percent: bug_start_end_change(row[:beginning], row[:remaining]),
        impact_average: row[:impact_count].positive? ? row[:impact_sum].to_f / row[:impact_count] : 0.0
      )
    end

    impact_summary_rows = bug_impact_summary_rows(bug_list, status_changes, period_start, period_end, closed_status_ids, closed_issue_ids)
    related_page_rows = bug_related_page_rows(bug_list, period_end, status_changes, closed_status_ids)
    critical_open_rows = bug_critical_open_rows(bug_list, period_end, status_changes, closed_status_ids)
    closed_analysis_report = bug_closed_analysis_report(bug_list, closed_at_by_issue, period_end)

    [sort_bug_analysis_rows(report_rows), totals, impact_summary_rows, related_page_rows, critical_open_rows, closed_analysis_report]
  end

  def sort_bug_analysis_rows(rows)
    sort_key = params[:bug_sort].to_s
    return rows.sort_by { |row| [-row[:remaining], -row[:found], row[:reason].to_s.downcase] } unless BUG_ANALYSIS_SORTABLE_FIELDS.include?(sort_key)

    direction_factor = bug_analysis_sort_direction(sort_key) == 'asc' ? 1 : -1
    rows.sort_by do |row|
      [
        bug_analysis_sort_value(row, sort_key, direction_factor),
        -row[:remaining].to_i,
        row[:reason].to_s.downcase
      ]
    end
  end

  def bug_analysis_sort_value(row, sort_key, direction_factor)
    return row[:reason].to_s.downcase if sort_key == 'reason'

    value = row[sort_key.to_sym]
    value = -Float::INFINITY if value.nil? && direction_factor == -1
    value = Float::INFINITY if value.nil? && direction_factor == 1
    direction_factor * value.to_f
  end

  def bug_analysis_sort_direction(sort_key)
    requested_dir = params[:bug_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    sort_key == 'reason' ? 'asc' : 'desc'
  end

  def empty_bug_analysis_totals
    {
      beginning: 0,
      found: 0,
      closed: 0,
      remaining: 0,
      change_percent: nil,
      impact_sum: 0,
      impact_count: 0,
      impact_average: 0.0,
      critical_open: 0,
      escaped: 0,
      leakage_percent: 0.0,
      beginning_issue_ids: [],
      found_issue_ids: [],
      closed_issue_ids: [],
      remaining_issue_ids: [],
      impact_issue_ids: [],
      critical_open_issue_ids: [],
      escaped_issue_ids: []
    }
  end

  def bug_leakage_source?(issue)
    source = issue.custom_value_for(BUG_SOURCE_CF_ID)&.value.to_s.downcase
    BUG_LEAKAGE_SOURCE_KEYWORDS.any? { |keyword| source.include?(keyword) }
  end

  def bug_closed_analysis_report(bug_list, closed_at_by_issue, period_end)
    closed_bugs = bug_list.select { |issue| closed_at_by_issue.key?(issue.id) }
    return empty_bug_closed_analysis_report if closed_bugs.empty?

    transitions_by_issue = load_transitions(closed_bugs)
    cycle_entries = closed_bugs.filter_map do |issue|
      hours = bug_closed_cycle_hours(issue, transitions_by_issue[issue.id] || [], closed_at_by_issue[issue.id])
      next if hours.blank?

      { issue_id: issue.id, hours: hours }
    end

    total_closed = closed_bugs.size
    {
      total_closed: total_closed,
      avg_cycle_hours: cycle_entries.any? ? cycle_entries.sum { |entry| entry[:hours] } / cycle_entries.size : nil,
      avg_cycle_issue_ids: cycle_entries.map { |entry| entry[:issue_id] },
      source_rows: bug_source_distribution_rows(closed_bugs, total_closed),
      related_page_rows: bug_related_page_distribution_rows(closed_bugs, total_closed)
    }
  end

  def empty_bug_closed_analysis_report
    {
      total_closed: 0,
      avg_cycle_hours: nil,
      avg_cycle_issue_ids: [],
      source_rows: [],
      related_page_rows: []
    }
  end

  def bug_closed_cycle_hours(issue, transitions, closed_at)
    periods = build_periods(transitions)
    start_time = periods.find { |period| status_role(period[:status]) == :in_progress }&.dig(:enter) || issue.created_on
    return unless start_time && closed_at && start_time < closed_at

    cycle_periods = periods.filter_map do |period|
      next if period[:enter].blank? || period[:exit].blank?
      next if period[:exit] <= start_time || period[:enter] >= closed_at

      clipped = period.dup
      clipped[:enter] = [period[:enter], start_time].max
      clipped[:exit] = [period[:exit], closed_at].min
      next if clipped[:exit] <= clipped[:enter]

      clipped
    end

    active_periods = remove_pause_time_from_periods(
      cycle_periods,
      pause_periods_for_summary(cycle_periods, tracker_family_for_issue(issue))
    )
    active_periods.sum { |period| period_hours(period) }
  end

  def bug_source_distribution_rows(issues, total)
    issues.group_by { |issue| issue.custom_value_for(BUG_SOURCE_CF_ID)&.value.presence || 'No Bug Source' }
          .map do |source, source_issues|
      {
        source: source,
        count: source_issues.size,
        percent: ratio(source_issues.size, total),
        issue_ids: source_issues.map(&:id)
      }
    end.sort_by { |row| [-row[:count], row[:source].to_s.downcase] }
  end

  def bug_related_page_distribution_rows(issues, total)
    return [] if bug_related_page_custom_fields.empty?

    issues.group_by { |issue| bug_related_page_value(issue).presence || 'Missing Related Page' }
          .map do |page, page_issues|
      {
        page: page,
        count: page_issues.size,
        percent: ratio(page_issues.size, total),
        issue_ids: page_issues.map(&:id)
      }
    end.sort_by { |row| [-row[:count], row[:page].to_s.downcase] }
  end

  def bug_impact_summary_rows(bug_list, status_changes, period_start, period_end, closed_status_ids, closed_issue_ids)
    metrics = { beginning: {sum: 0, count: 0}, found: {sum: 0, count: 0}, closed: {sum: 0, count: 0}, remaining: {sum: 0, count: 0} }

    bug_list.each do |issue|
      impact = issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i
      next unless impact.positive?

      if issue.created_on <= period_start && !historically_closed?(issue, status_changes[issue.id], period_start, closed_status_ids)
        metrics[:beginning][:sum] += impact
        metrics[:beginning][:count] += 1
      end
      if issue.created_on >= period_start && issue.created_on <= period_end
        metrics[:found][:sum] += impact
        metrics[:found][:count] += 1
      end
      if closed_issue_ids.include?(issue.id)
        metrics[:closed][:sum] += impact
        metrics[:closed][:count] += 1
      end
      if issue.created_on <= period_end && !historically_closed?(issue, status_changes[issue.id], period_end, closed_status_ids)
        metrics[:remaining][:sum] += impact
        metrics[:remaining][:count] += 1
      end
    end

    [
      {
        item: 'Sum of Bug Impact Rating',
        beginning: metrics[:beginning][:sum],
        found: metrics[:found][:sum],
        closed: metrics[:closed][:sum],
        remaining: metrics[:remaining][:sum]
      },
      {
        item: 'Average Bug Impact Rating',
        beginning: metrics[:beginning][:count].positive? ? (metrics[:beginning][:sum].to_f / metrics[:beginning][:count]).round(1) : '-',
        found: metrics[:found][:count].positive? ? (metrics[:found][:sum].to_f / metrics[:found][:count]).round(1) : '-',
        closed: metrics[:closed][:count].positive? ? (metrics[:closed][:sum].to_f / metrics[:closed][:count]).round(1) : '-',
        remaining: metrics[:remaining][:count].positive? ? (metrics[:remaining][:sum].to_f / metrics[:remaining][:count]).round(1) : '-'
      }
    ]
  end

  def bug_related_page_rows(bug_list, period_end, status_changes, closed_status_ids)
    return [] if bug_related_page_custom_fields.empty?

    remaining_bugs = bug_list.select do |issue|
      issue.created_on <= period_end && !historically_closed?(issue, status_changes[issue.id], period_end, closed_status_ids)
    end
    total_remaining = remaining_bugs.size
    return [] if total_remaining.zero?

    page_groups = remaining_bugs.group_by do |issue|
      bug_related_page_value(issue).presence || 'Missing Related Page'
    end

    page_groups.map do |page, page_bugs|
      impact_values = page_bugs.map { |b| b.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i }.select(&:positive?)
      avg_impact = impact_values.any? ? (impact_values.sum.to_f / impact_values.size).round(1) : 0.0
      count = page_bugs.size
      risk = count >= 5 || avg_impact >= 3 ? 'High' : (count >= 2 || avg_impact >= 2 ? 'Medium' : 'Low')
      {
        page: page,
        count: count,
        percent: ratio(count, total_remaining),
        impact_average: avg_impact,
        risk: risk,
        issue_ids: page_bugs.map(&:id)
      }
    end.sort_by { |row| [-row[:count], row[:page].to_s.downcase] }
  end

  def bug_critical_open_rows(bug_list, period_end, status_changes, closed_status_ids)
    today = User.current.today

    remaining_critical = bug_list.select do |issue|
      next false if issue.created_on > period_end
      next false if historically_closed?(issue, status_changes[issue.id], period_end, closed_status_ids)

      impact = issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i
      impact >= 3 || priority_performance_ticket?(issue)
    end
    owner_ages = ticket_owner_durations(remaining_critical, today)

    remaining_critical.map do |issue|
      impact = issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i
      page = bug_related_page_value(issue).presence || '-'
      last_update_days = issue.updated_on.present? ? [(today - issue.updated_on.to_date).to_i, 0].max : nil

      age = owner_ages[issue.id]
      risk = if (age && age > 14) || impact >= 4
               'High'
             elsif (age && age > 7) || impact >= 3
               'Medium'
             else
               'Low'
             end

      {
        issue_id: issue.id,
        issue: issue,
        subject: issue.subject,
        page_module: page,
        bug_source: issue.custom_value_for(BUG_SOURCE_CF_ID)&.value.presence || '-',
        priority: issue.priority&.name || '-',
        impact_rating: impact.positive? ? impact : '-',
        owner: ticket_owner_info(issue).last,
        status: issue.status&.name || '-',
        last_update_days: last_update_days,
        risk: risk
      }
    end.sort_by { |row| [row[:risk] == 'High' ? 0 : (row[:risk] == 'Medium' ? 1 : 2), -(row[:impact_rating].is_a?(Integer) ? row[:impact_rating] : 0)] }
  end

  def bug_related_page_cf_id
    return @bug_related_page_cf_id if defined?(@bug_related_page_cf_id)

    @bug_related_page_cf_id = bug_related_page_custom_fields.first&.id
  end

  def bug_related_page_custom_fields
    return @bug_related_page_custom_fields if defined?(@bug_related_page_custom_fields)

    fields = CustomField.where(type: 'IssueCustomField', name: BUG_RELATED_PAGE_CF_NAMES).to_a
    @bug_related_page_custom_fields =
      fields.sort_by do |field|
        [
          BUG_RELATED_PAGE_CF_NAMES.index(field.name).presence || BUG_RELATED_PAGE_CF_NAMES.size,
          field.id
        ]
      end
  end

  def bug_related_page_value(issue)
    bug_related_page_custom_fields.each do |field|
      value = issue.custom_value_for(field.id)&.value.presence
      return value if value.present?
    end

    nil
  end

  def bug_impact_rating(issue)
    issue.custom_value_for(BUG_IMPACT_RATING_CF_ID)&.value.to_i
  end

  def bug_terminal_status_ids
    IssueStatus.where(is_closed: true)
               .or(IssueStatus.where(name: STATUS_NAMES.fetch(:done) + STATUS_NAMES.fetch(:archived)))
               .pluck(:id)
               .map(&:to_s)
  end

  def bug_closed_issue_ids(issue_ids, closed_status_ids, period_start, period_end)
    require 'set'
    return Set.new if issue_ids.empty? || closed_status_ids.empty?

    Set.new(
      JournalDetail.joins(:journal)
                   .where(
                     journals: {
                       journalized_type: 'Issue',
                       journalized_id: issue_ids,
                       created_on: period_start..period_end
                     },
                     property: 'attr',
                     prop_key: 'status_id',
                     value: closed_status_ids
                   )
                   .pluck('journals.journalized_id')
                   .map(&:to_i)
    )
  end

  def bug_closed_at_by_issue(issue_ids, closed_status_ids, period_start, period_end)
    return {} if issue_ids.empty? || closed_status_ids.empty?

    rows = JournalDetail.joins(:journal)
                        .where(
                          journals: {
                            journalized_type: 'Issue',
                            journalized_id: issue_ids,
                            created_on: period_start..period_end
                          },
                          property: 'attr',
                          prop_key: 'status_id',
                          value: closed_status_ids
                        )
                        .select(
                          'journals.journalized_id AS issue_id',
                          'journals.created_on AS closed_at'
                        )
                        .order('journals.journalized_id ASC, journals.created_on ASC')

    rows.each_with_object({}) do |row, hash|
      issue_id = row.issue_id.to_i
      hash[issue_id] ||= row.closed_at
    end
  end

  def historically_closed?(issue, changes, snapshot_time, closed_status_ids)
    status_id = historical_attribute_value(issue.status_id, changes, snapshot_time)
    closed_status_ids.include?(status_id.to_s)
  end

  def ratio(numerator, denominator)
    return 0.0 if denominator.to_f <= 0

    numerator.to_f / denominator.to_f
  end

  def bug_start_end_change(beginning, remaining)
    return nil if beginning.to_i <= 0

    (remaining.to_f - beginning.to_f) / beginning.to_f
  end

  def flow_period_dates
    start_date = parse_report_date(params[:flow_start_date]) || (User.current.today - 13)
    end_date = parse_report_date(params[:flow_end_date]) || User.current.today

    start_date, end_date = end_date, start_date if start_date > end_date
    [start_date, end_date]
  end

  def parse_report_date(value)
    return if value.blank?

    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def flow_snapshot_dates(start_date, end_date)
    return [start_date] if start_date == end_date

    day_count = (end_date - start_date).to_i
    if day_count <= 31
      (start_date..end_date).to_a
    else
      dates = []
      current = start_date
      while current <= end_date
        dates << current
        current += 7
      end
      dates << end_date unless dates.last == end_date
      dates
    end
  end

  def flow_report_issues
    return [] unless @query&.valid?

    issues = dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:status, :tracker, { custom_values: :custom_field }]
    )

    allowed_owner_values = ticket_owner_values_for_role(@selected_owner_role&.id)
    return issues unless allowed_owner_values

    issues.select do |issue|
      owner_value, = ticket_owner_info(issue)
      allowed_owner_values.include?(owner_value.to_s)
    end
  end

  def compute_flow_trends(issues, snapshot_dates)
    return [[], [], { issues: 0, snapshots: snapshot_dates.size, start_total: 0, end_total: 0 }] if issues.empty? || snapshot_dates.empty?

    issue_ids = issues.map(&:id)
    status_changes = load_attribute_changes(issue_ids, 'status_id')
    tracker_changes = load_attribute_changes(issue_ids, 'tracker_id')
    status_names = IssueStatus.pluck(:id, :name).to_h.transform_keys(&:to_s)
    tracker_names = Tracker.pluck(:id, :name).to_h.transform_keys(&:to_s)

    status_counts = Hash.new { |hash, label| hash[label] = Array.new(snapshot_dates.size, 0) }
    tracker_counts = Hash.new { |hash, label| hash[label] = Array.new(snapshot_dates.size, 0) }

    snapshot_dates.each_with_index do |date, index|
      snapshot_time = date.end_of_day

      issues.each do |issue|
        next if issue.created_on && issue.created_on > snapshot_time

        status_id = historical_attribute_value(issue.status_id, status_changes[issue.id], snapshot_time)
        tracker_id = historical_attribute_value(issue.tracker_id, tracker_changes[issue.id], snapshot_time)

        status_counts[status_names[status_id.to_s] || "Status ##{status_id}"][index] += 1
        tracker_counts[tracker_names[tracker_id.to_s] || "Tracker ##{tracker_id}"][index] += 1
      end
    end

    period_days = flow_trend_period_days(snapshot_dates)
    status_rows = build_status_flow_rows(status_counts, period_days)
    tracker_rows = build_flow_rows(tracker_counts, period_days)
    summary = {
      issues: issues.size,
      snapshots: snapshot_dates.size,
      start_total: status_rows.sum { |row| row[:counts].first.to_i },
      end_total: status_rows.sum { |row| row[:counts].last.to_i }
    }

    [status_rows, tracker_rows, summary]
  end

  def load_attribute_changes(issue_ids, prop_key)
    return {} if issue_ids.empty?

    rows = JournalDetail.joins(:journal)
                        .where(
                          journals: {
                            journalized_type: 'Issue',
                            journalized_id: issue_ids
                          },
                          property: 'attr',
                          prop_key: prop_key
                        )
                        .select(
                          'journals.journalized_id AS issue_id',
                          'journals.created_on AS changed_at',
                          'journal_details.old_value AS old_value',
                          'journal_details.value AS value'
                        )
                        .order('journals.journalized_id ASC, journals.created_on ASC, journals.id ASC, journal_details.id ASC')

    rows.group_by { |row| row.issue_id.to_i }
  end

  def load_custom_field_changes(issue_ids, custom_field_id)
    return {} if issue_ids.empty?

    rows = JournalDetail.joins(:journal)
                        .where(
                          journals: {
                            journalized_type: 'Issue',
                            journalized_id: issue_ids
                          },
                          property: 'cf',
                          prop_key: custom_field_id.to_s
                        )
                        .select(
                          'journals.journalized_id AS issue_id',
                          'journals.created_on AS changed_at',
                          'journal_details.old_value AS old_value',
                          'journal_details.value AS value'
                        )
                        .order('journals.journalized_id ASC, journals.created_on ASC, journals.id ASC, journal_details.id ASC')

    rows.group_by { |row| row.issue_id.to_i }
  end

  def historical_attribute_value(current_value, changes, snapshot_time)
    value = current_value

    Array(changes).reverse_each do |change|
      next unless change.changed_at && change.changed_at > snapshot_time

      value = change.old_value
    end

    value
  end

  def build_flow_rows(counts_by_label, period_days = nil)
    counts_by_label.map do |label, counts|
      change = counts.last.to_i - counts.first.to_i
      {
        label: label,
        counts: counts,
        change: change,
        rate: flow_weekly_rate(change, period_days)
      }
    end.sort_by { |row| [-row[:counts].last.to_i, row[:label].to_s.downcase] }
  end

  def build_status_flow_rows(counts_by_label, period_days = nil)
    rows_by_label = counts_by_label.transform_values do |counts|
      change = counts.last.to_i - counts.first.to_i
      {
        counts: counts,
        change: change,
        rate: flow_weekly_rate(change, period_days)
      }
    end

    ordered_rows = FLOW_STATUS_ORDER.filter_map do |label|
      next unless rows_by_label.key?(label)

      row = rows_by_label.delete(label).merge(label: label)
      row[:separator_before] = FLOW_STATUS_SEPARATOR_BEFORE.include?(label)
      row
    end

    extra_rows = rows_by_label.map do |label, values|
      values.merge(label: label, separator_before: ordered_rows.any?)
    end.sort_by { |row| row[:label].to_s.downcase }

    ordered_rows + extra_rows
  end

  def compute_flow_return_reason_rows(issues)
    return [] if issues.empty?

    issue_ids = issues.map(&:id)
    returned_status_ids = IssueStatus.where(name: STATUS_NAMES.fetch(:returned)).pluck(:id).map(&:to_s)
    return [] if returned_status_ids.empty?

    period_start = @flow_start_date.beginning_of_day
    period_end = @flow_end_date.end_of_day
    reason_by_issue = issues.each_with_object({}) do |issue, hash|
      reason_value = issue.custom_value_for(RETURN_REASON_CF_ID)&.value.presence || 'No Return Reason'
      hash[issue.id] = reason_value
    end

    counts = Hash.new(0)
    JournalDetail.joins(:journal)
                 .where(
                   journals: {
                     journalized_type: 'Issue',
                     journalized_id: issue_ids,
                     created_on: period_start..period_end
                   },
                   property: 'attr',
                   prop_key: 'status_id',
                   value: returned_status_ids
                 )
                 .pluck('journals.journalized_id')
                 .each do |issue_id|
                   counts[reason_by_issue[issue_id.to_i] || 'No Return Reason'] += 1
                 end

    total = counts.values.sum
    return [] if total.zero?

    counts.map do |reason, count|
      {
        reason: reason,
        count: count,
        percent: count.to_f / total.to_f
      }
    end.sort_by { |row| [-row[:count], row[:reason].to_s.downcase] }
  end

  def flow_trend_period_days(snapshot_dates)
    return 0.0 if snapshot_dates.blank? || snapshot_dates.size < 2

    (snapshot_dates.last - snapshot_dates.first).to_f
  end

  def flow_weekly_rate(change, period_days = nil)
    days = if period_days.nil?
             return 0.0 if @flow_start_date.blank? || @flow_end_date.blank?

             (@flow_end_date - @flow_start_date).to_f
           else
             period_days.to_f
           end
    return 0.0 if days <= 0

    change.to_f / (days / 7.0)
  end

  def build_report_sections(issues_data)
    grouped = issues_data.group_by { |item| item[:family_key] }

    TRACKER_FAMILY_ORDER.filter_map do |family_key|
      items = grouped[family_key] || []
      next if items.empty?

      {
        family_key: family_key,
        label: TRACKER_FAMILY_DEFINITIONS.fetch(family_key).fetch(:label),
        items: sort_report_issues_data(items, family_key)
      }
    end
  end

  def sort_report_issues_data(issues_data, family_key)
    sort_key = params[:report_sort].to_s
    return issues_data unless report_sortable_fields_for_family(family_key).include?(sort_key)
    return issues_data unless report_sort_applies_to_family?(family_key)

    direction_factor = params[:report_dir].to_s == 'asc' ? 1 : -1

    issues_data.sort_by do |item|
      [
        direction_factor * report_sort_numeric_value(item, sort_key, family_key),
        report_sort_tie_breaker(item, sort_key, family_key),
        item[:issue].id
      ]
    end
  end

  def report_sort_applies_to_family?(family_key)
    requested_family = params[:report_family].to_s
    requested_family.blank? || requested_family == family_key.to_s
  end

  def report_sortable_fields_for_family(family_key)
    extra_fields = %w[TOTAL ON_HOLD]
    extra_fields << 'PENDING' unless family_key.to_sym == :customer_support
    (FAMILY_DURATION_KEYS.fetch(family_key).map(&:to_s) + extra_fields + %w[CALENDAR_TOTAL lead_time peak bottleneck_ratio total_returns]).concat(FAMILY_COUNTER_KEYS.fetch(family_key).map(&:to_s))
  end

  def report_sort_numeric_value(item, sort_key, family_key)
    durations = item[:durations]

    case sort_key
    when 'peak'
      report_peak_duration_value(durations, family_key)
    when 'bottleneck_ratio'
      report_bottleneck_ratio(durations, family_key)
    when 'lead_time'
      item[:lead_time_hours].to_f
    when 'total_returns'
      ALL_COUNTER_KEYS.sum { |key| durations[key].to_i }
    when *ALL_COUNTER_KEYS.map(&:to_s)
      durations[sort_key.to_sym].to_i
    else
      durations[sort_key.to_sym].to_f
    end
  end

  def report_sort_tie_breaker(item, sort_key, family_key)
    return report_peak_duration_index(item[:durations], family_key) if sort_key == 'peak'

    0
  end

  def report_peak_duration_value(durations, family_key)
    FAMILY_DURATION_KEYS.fetch(family_key).map { |key| durations[key].to_f }.max || 0.0
  end

  def report_peak_duration_index(durations, family_key)
    FAMILY_DURATION_KEYS.fetch(family_key)
                        .each_with_index
                        .max_by { |(key, index)| [durations[key].to_f, -index] }
                        &.last || 0
  end

  def report_bottleneck_ratio(durations, family_key)
    total = durations[:TOTAL].to_f
    return 0.0 unless total.positive?

    report_peak_duration_value(durations, family_key) / total
  end

  # ---------------------------------------------------------------
  # TICKET OWNER PERFORMANCE - period commitment and activity report
  # ---------------------------------------------------------------
  def owner_performance_period_dates
    today = User.current.today
    previous_month = today.prev_month
    start_date = parse_report_date(params[:owner_start_date]) || previous_month.beginning_of_month
    end_date = parse_report_date(params[:owner_end_date]) || previous_month.end_of_month

    start_date, end_date = end_date, start_date if start_date > end_date
    [start_date, end_date]
  end

  def owner_performance_owner_options(role_id:, include_locked_users: false)
    owner_values =
      if role_id.present?
        ticket_owner_values_for_role(role_id)
      else
        Member.where(project_id: project_and_subproject_ids).distinct.pluck(:user_id).compact.map(&:to_s)
      end

    Array(owner_values).uniq.filter_map do |owner_value|
      next if !include_locked_users && locked_ticket_owner_value?(owner_value)

      [ticket_owner_user_name(owner_value), owner_value.to_s]
    end.sort_by { |name, _value| name.to_s.downcase }
  end

  def compute_ticket_owner_performance_report(start_date, end_date, role_id:, owner_user_id: nil, include_locked_users: false)
    report = empty_owner_performance_report(start_date, end_date)
    return report unless @query&.valid?

    issues = owner_performance_issues
    return report if issues.empty?

    issue_ids = issues.map(&:id)
    issue_by_id = issues.index_by(&:id)
    transitions_by_issue = load_transitions(issues)
    status_changes = load_attribute_changes(issue_ids, 'status_id')
    owner_changes = load_custom_field_changes(issue_ids, TICKET_OWNER_CF_ID)
    closed_status_ids = IssueStatus.where(is_closed: true).pluck(:id).map(&:to_s).to_set
    start_snapshot = (start_date - 1).end_of_day
    end_snapshot = end_date.end_of_day
    period_start = start_date.beginning_of_day
    commitment_period_start = period_start
    period_end = (end_date + 1).beginning_of_day
    allowed_owner_values = ticket_owner_values_for_role(role_id)
    selected_owner_value = owner_user_id.to_s.presence

    owner_allowed = lambda do |owner_value|
      value = owner_value.to_s.presence
      next false if value.blank? && role_id.present?
      next false if allowed_owner_values && !allowed_owner_values.include?(value.to_s)
      next false if selected_owner_value.present? && value.to_s != selected_owner_value
      next false if !include_locked_users && locked_ticket_owner_value?(value)

      true
    end

    rows = {}
    row_for = lambda do |owner_value|
      key = owner_value.to_s.presence || '__unassigned__'
      rows[key] ||= new_owner_performance_work_row(owner_value)
    end

    global = Hash.new { |hash, key| hash[key] = Set.new }
    commitment_owner_by_issue = {}
    done_at_by_issue = {}
    delivery_owner_by_issue = {}

    issues.each do |issue|
      next if issue.created_on.blank? || issue.created_on > start_snapshot

      # Current due dates and Ticket Owner; status remains historical.
      due_date = issue.due_date
      next unless due_date && due_date < start_date
      next if historically_closed?(issue, status_changes[issue.id], start_snapshot, closed_status_ids)

      owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], start_snapshot)
      next unless owner_allowed.call(owner_value)

      row = row_for.call(owner_value)
      owner_performance_add_metric(row, :beginning_total, issue.id)
      global[:beginning_total] << issue.id
      commitment_owner_by_issue[issue.id] = owner_value

      if issue.status&.is_closed?
        closed_at = owner_performance_latest_closed_at(issue, transitions_by_issue[issue.id])
        bucket = closed_at && closed_at < period_end ? :beginning_paid_in_period : :beginning_paid_after_period
      else
        bucket = :beginning_still_open
      end

      owner_performance_add_metric(row, bucket, issue.id)
      global[bucket] << issue.id
    end

    issues.each do |issue|
      next if global[:beginning_total].include?(issue.id)
      next if issue.created_on.blank? || issue.created_on >= period_end
      next if issue.created_on <= start_snapshot && historically_closed?(issue, status_changes[issue.id], start_snapshot, closed_status_ids)

      due_date = issue.due_date
      next unless due_date && due_date >= start_date && due_date <= end_date

      owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], due_date.end_of_day)
      next unless owner_allowed.call(owner_value)

      row = row_for.call(owner_value)
      owner_performance_add_metric(row, :new_commitment, issue.id)
      global[:new_commitment] << issue.id
      commitment_owner_by_issue[issue.id] = owner_value
    end

    commitment_owner_by_issue.each do |issue_id, owner_value|
      owner_performance_add_metric(row_for.call(owner_value), :total_commitment, issue_id)
      global[:total_commitment] << issue_id
    end

    issues.each do |issue|
      done_event = Array(transitions_by_issue[issue.id]).reverse.find do |transition|
        !transition[:synthetic] &&
          status_role(transition[:to_status]) == :done &&
          transition[:changed_at] >= commitment_period_start &&
          transition[:changed_at] < period_end
      end
      next unless done_event
      next unless issue.status&.is_closed?
      next unless historically_closed?(issue, status_changes[issue.id], end_snapshot, closed_status_ids)

      done_at_by_issue[issue.id] = done_event[:changed_at]
      if commitment_owner_by_issue.key?(issue.id)
        owner_value = commitment_owner_by_issue[issue.id]
        row = row_for.call(owner_value)
        owner_performance_add_metric(row, :done_committed, issue.id)
        global[:done_committed] << issue.id
      else
        owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], done_event[:changed_at])
        next unless owner_allowed.call(owner_value)

        row = row_for.call(owner_value)
        owner_performance_add_metric(row, :other_done, issue.id)
        global[:other_done] << issue.id
      end

      delivery_owner_by_issue[issue.id] = owner_value
      owner_performance_add_metric(row, :total_done, issue.id)
      global[:total_done] << issue.id
    end

    issues.each do |issue|
      next if issue.created_on.blank? || issue.created_on > end_snapshot

      due_date = issue.due_date
      next unless due_date && due_date <= end_date
      next if historically_closed?(issue, status_changes[issue.id], end_snapshot, closed_status_ids)

      owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], end_snapshot)
      next unless owner_allowed.call(owner_value)

      row = row_for.call(owner_value)
      owner_performance_add_metric(row, :end_debt_total, issue.id)
      global[:end_debt_total] << issue.id

      bucket = issue.status&.is_closed? ? :end_debt_now_paid : :end_debt_still_open
      owner_performance_add_metric(row, bucket, issue.id)
      global[bucket] << issue.id
    end

    entries = time_utilization_entries(issue_ids, start_date, end_date)
    entries.each do |entry|
      issue = issue_by_id[entry.issue_id]
      next unless issue && entry.user_id

      owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], entry.spent_on.end_of_day)
      next unless owner_allowed.call(owner_value)

      row = row_for.call(owner_value)
      owner_performance_add_metric(row, :spent_time_tickets, issue.id)
      global[:spent_time_tickets] << issue.id
    end

    period_journals = owner_performance_period_journals(issue_ids, period_start, period_end)
    period_journals.each do |journal|
      issue = issue_by_id[journal.journalized_id.to_i]
      next unless issue && journal.user_id

      owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], journal.created_on)
      next unless owner_allowed.call(owner_value)

      row = row_for.call(owner_value)
      owner_performance_add_metric(row, :updated_tickets, issue.id)
      global[:updated_tickets] << issue.id
    end

    owner_performance_finalize_activity(rows, global)

    return_events = []
    issues.each do |issue|
      Array(transitions_by_issue[issue.id]).each do |transition|
        next if transition[:synthetic]
        next unless transition[:changed_at] >= period_start && transition[:changed_at] < period_end
        next unless status_role(transition[:to_status]) == :returned

        return_code = owner_performance_return_code(transition[:from_status])
        next unless return_code

        event_owner_value = owner_performance_owner_value_at(issue, owner_changes[issue.id], transition[:changed_at])
        delivery_owner_value = delivery_owner_by_issue[issue.id] || event_owner_value
        next unless owner_allowed.call(delivery_owner_value)

        event = {
          issue_id: issue.id,
          owner_value: event_owner_value.to_s.presence,
          owner: ticket_owner_display_name(event_owner_value),
          delivery_owner_value: delivery_owner_value.to_s.presence,
          delivery_owner: ticket_owner_display_name(delivery_owner_value),
          code: return_code,
          changed_at: transition[:changed_at]
        }
        return_events << event
        row_for.call(delivery_owner_value)[:return_events] << event
        global[:returned_tickets] << issue.id
      end
    end

    updated_issue_ids = period_journals.map { |journal| journal.journalized_id.to_i }.to_set
    issues.each do |issue|
      updated_issue_ids << issue.id if issue.created_on && issue.created_on >= period_start && issue.created_on < period_end
    end

    commitment_owner_by_issue.each do |issue_id, owner_value|
      row = row_for.call(owner_value)
      unless updated_issue_ids.include?(issue_id)
        owner_performance_add_metric(row, :without_update, issue_id)
        global[:without_update] << issue_id
      end

      idle_hours = owner_performance_idle_hours(transitions_by_issue[issue_id], period_start, period_end)
      next unless idle_hours.positive?

      row[:idle_hours_by_issue][issue_id] = idle_hours
      owner_performance_add_metric(row, :idle_tickets, issue_id)
      global[:idle_tickets] << issue_id
    end

    complexity_by_issue_id = issues.each_with_object({}) do |issue, weights|
      weights[issue.id] = complexity_weight(issue)
    end
    delivery_rows = rows.values.map do |row|
      delivery_row = owner_performance_delivery_row(row, global[:total_commitment].size)
      delivery_row.merge(
        committed_points: owner_performance_points_metric(delivery_row[:total_commitment][:issue_ids], complexity_by_issue_id),
        completed_points: owner_performance_points_metric(delivery_row[:total_done][:issue_ids], complexity_by_issue_id)
      )
    end
    delivery_rows = sort_owner_performance_delivery_rows(delivery_rows)

    no_update_rows = delivery_rows.filter_map do |delivery_row|
      source = rows[delivery_row[:owner_value].to_s.presence || '__unassigned__']
      next unless source && source[:metrics][:total_commitment].any?

      {
        owner_id: delivery_row[:owner_id],
        owner_value: delivery_row[:owner_value],
        owner: delivery_row[:owner],
        commitment: owner_performance_metric(source[:metrics][:total_commitment]),
        without_update: owner_performance_metric(source[:metrics][:without_update]),
        ratio: ratio(source[:metrics][:without_update].size, source[:metrics][:total_commitment].size)
      }
    end

    idle_rows = delivery_rows.filter_map do |delivery_row|
      source = rows[delivery_row[:owner_value].to_s.presence || '__unassigned__']
      next unless source && source[:metrics][:total_commitment].any?

      idle_values = source[:idle_hours_by_issue].values
      maximum = idle_values.max.to_f
      {
        owner_id: delivery_row[:owner_id],
        owner_value: delivery_row[:owner_value],
        owner: delivery_row[:owner],
        commitment: owner_performance_metric(source[:metrics][:total_commitment]),
        idle_tickets: owner_performance_metric(source[:metrics][:idle_tickets]),
        avg_idle_hours: idle_values.any? ? idle_values.sum / idle_values.size : 0.0,
        max_idle_hours: maximum,
        max_idle_issue_ids: source[:idle_hours_by_issue].select { |_id, hours| hours == maximum }.keys.sort
      }
    end

    rework_rows, rework_audit_rows = owner_performance_rework_rows(
      rows,
      delivery_rows,
      issue_by_id,
      transitions_by_issue,
      entries,
      done_at_by_issue,
      period_start,
      period_end
    )

    beginning_total_ids = global[:beginning_total]
    total_commitment_ids = global[:total_commitment]
    total_done_ids = global[:total_done]

    summary_metric = lambda do |ids|
      owner_performance_metric(ids).merge(
        complexity_points: owner_performance_points_metric(ids, complexity_by_issue_id)
      )
    end

    {
      period: { start: start_date, end: end_date, generated_at: Time.current },
      owner_change_rows: owner_performance_change_rows(issues, owner_changes, period_start, period_end, owner_allowed),
      totals: {
        owner_count: delivery_rows.size,
        committed: owner_performance_metric(total_commitment_ids),
        done_committed: owner_performance_metric(global[:done_committed]),
        completion_rate: ratio(global[:done_committed].size, total_commitment_ids.size),
        returned_tickets: owner_performance_metric(global[:returned_tickets]),
        return_events: return_events.size,
        return_issue_ids: global[:returned_tickets].to_a.sort,
        end_debt: owner_performance_metric(global[:end_debt_total])
      },
      commitment: {
        beginning_paid_in_period: summary_metric.call(global[:beginning_paid_in_period]),
        beginning_paid_after_period: summary_metric.call(global[:beginning_paid_after_period]),
        beginning_still_open: summary_metric.call(global[:beginning_still_open]),
        beginning_total: summary_metric.call(beginning_total_ids),
        new_commitment: summary_metric.call(global[:new_commitment]),
        total_commitment: summary_metric.call(total_commitment_ids)
      },
      activity: {
        spent_time_tickets: summary_metric.call(global[:spent_time_tickets]),
        additional_updated_tickets: summary_metric.call(global[:additional_updated_tickets]),
        total_worked_tickets: summary_metric.call(global[:total_worked_tickets])
      },
      completion: {
        done_committed: summary_metric.call(global[:done_committed]),
        other_done: summary_metric.call(global[:other_done]),
        total_done: summary_metric.call(total_done_ids),
        end_debt_now_paid: summary_metric.call(global[:end_debt_now_paid]),
        end_debt_still_open: summary_metric.call(global[:end_debt_still_open]),
        end_debt_total: summary_metric.call(global[:end_debt_total])
      },
      delivery_rows: delivery_rows,
      status_rows: owner_performance_status_rows(total_done_ids, transitions_by_issue, period_start, period_end),
      no_update_rows: no_update_rows,
      idle_rows: idle_rows,
      rework_rows: rework_rows,
      rework_audit_rows: rework_audit_rows,
      return_event_rows: return_events.sort_by { |event| [event[:changed_at], event[:issue_id], event[:code].to_s] }
    }
  end

  def owner_performance_finalize_activity(rows, global)
    rows.each_value do |row|
      metrics = row[:metrics]
      metrics[:additional_updated_tickets] = metrics[:updated_tickets] - metrics[:spent_time_tickets]
      metrics[:total_worked_tickets] = metrics[:updated_tickets] | metrics[:spent_time_tickets]
    end

    # A ticket updated by one owner may have time logged by another owner.
    # Exclude it from E at report scope so distinct-ticket totals satisfy D + E = F.
    global[:additional_updated_tickets] = global[:updated_tickets] - global[:spent_time_tickets]
    global[:total_worked_tickets] = global[:updated_tickets] | global[:spent_time_tickets]
  end

  def owner_performance_issues
    issues = dashboard_query_issues(
      order: "#{Issue.table_name}.id ASC",
      include: [:project, :status, :author, :assigned_to, :tracker, :priority, { custom_values: :custom_field }]
    )
    filter_sprint_drilldown_issues(issues)
  end

  def owner_performance_period_journals(issue_ids, period_start, period_end)
    return [] if issue_ids.empty?

    Journal.where(journalized_type: 'Issue', journalized_id: issue_ids)
           .where('journals.created_on >= ? AND journals.created_on < ?', period_start, period_end)
           .select(:id, :journalized_id, :user_id, :created_on)
           .order(:created_on, :id)
           .to_a
  end

  def owner_performance_change_rows(issues, changes, period_start, period_end, owner_allowed)
    issues.filter_map do |issue|
      next unless issue.respond_to?(:visible_custom_field_values)
      next unless issue.visible_custom_field_values.any? { |value| value.custom_field.id == TICKET_OWNER_CF_ID }

      events = Array(changes[issue.id]).filter_map do |change|
        old_value, new_value = change.old_value.to_s, change.value.to_s
        next if old_value.blank? || old_value == new_value
        next unless change.changed_at >= period_start && change.changed_at < period_end
        next unless owner_allowed.call(old_value) || owner_allowed.call(new_value)

        { at: change.changed_at, old_owner: ticket_owner_display_name(old_value), new_owner: ticket_owner_display_name(new_value) }
      end
      { issue: issue, changes: events } if events.any?
    end
  end

  def owner_performance_owner_value_at(issue, _changes, _snapshot_time)
    issue.custom_value_for(TICKET_OWNER_CF_ID)&.value.to_s.presence
  end

  def owner_performance_latest_closed_at(issue, transitions)
    return issue.closed_on if issue.closed_on

    closed_transition = Array(transitions).reverse.find do |transition|
      !transition[:synthetic] && %i[done archived].include?(status_role(transition[:to_status]))
    end
    closed_transition&.dig(:changed_at)
  end

  def owner_performance_return_code(from_status)
    {
      feedback: :r1,
      review: :r2,
      ready_merge: :r3,
      final_check: :r4,
      done: :r5
    }[status_role(from_status)]
  end

  def new_owner_performance_work_row(owner_value)
    owner_id = owner_value.to_s.to_i
    {
      owner_id: owner_id.positive? ? owner_id : nil,
      owner_value: owner_value.to_s.presence,
      owner: ticket_owner_display_name(owner_value),
      metrics: Hash.new { |hash, key| hash[key] = Set.new },
      return_events: [],
      idle_hours_by_issue: {}
    }
  end

  def owner_performance_add_metric(row, key, issue_id)
    row[:metrics][key] << issue_id.to_i
  end

  def owner_performance_metric(issue_ids)
    raw_ids = issue_ids.respond_to?(:to_a) ? issue_ids.to_a : Array(issue_ids)
    ids = raw_ids.map(&:to_i).reject(&:zero?).uniq.sort
    { count: ids.size, issue_ids: ids }
  end

  def owner_performance_delivery_row(row, total_commitment_count)
    metrics = row[:metrics]
    done_ids = metrics[:total_done]
    # Return reporting is period-based. Keep every R1-R5 transition attributed
    # to this owner in the selected period, including tickets that were not in
    # Total Done at RED. The page-level KPI uses the same event population.
    delivery_events = row[:return_events]
    returns = %i[r1 r2 r3 r4 r5].each_with_object({}) do |code, memo|
      events = delivery_events.select { |event| event[:code] == code }
      memo[code] = { events: events.size, issue_ids: events.map { |event| event[:issue_id] }.uniq.sort }
    end
    returned_ids = delivery_events.map { |event| event[:issue_id] }.uniq

    {
      owner_id: row[:owner_id],
      owner_value: row[:owner_value],
      owner: row[:owner],
      beginning_debt: owner_performance_metric(metrics[:beginning_total]),
      new_commitment: owner_performance_metric(metrics[:new_commitment]),
      total_commitment: owner_performance_metric(metrics[:total_commitment]),
      ticket_share: ratio(metrics[:total_commitment].size, total_commitment_count),
      done_committed: owner_performance_metric(metrics[:done_committed]),
      other_done: owner_performance_metric(metrics[:other_done]),
      total_done: owner_performance_metric(metrics[:total_done]),
      returned_tickets: owner_performance_metric(returned_ids),
      return_rate: ratio(returned_ids.size, done_ids.size),
      returns: returns,
      total_return_events: delivery_events.size,
      total_return_issue_ids: returned_ids.sort,
      end_debt_now_paid: owner_performance_metric(metrics[:end_debt_now_paid]),
      end_debt_still_open: owner_performance_metric(metrics[:end_debt_still_open]),
      end_debt_total: owner_performance_metric(metrics[:end_debt_total]),
      debt_ratio: ratio(metrics[:end_debt_total].size, metrics[:total_commitment].size)
    }
  end

  def owner_performance_points_metric(issue_ids, complexity_by_issue_id)
    ids = owner_performance_metric(issue_ids)[:issue_ids]
    weighted_ids, missing_ids = ids.partition do |issue_id|
      weight = complexity_by_issue_id[issue_id].to_f
      weight.finite? && weight.positive?
    end
    {
      points: weighted_ids.sum { |issue_id| complexity_by_issue_id[issue_id].to_f },
      issue_ids: weighted_ids,
      missing_issue_ids: missing_ids
    }
  end

  def owner_performance_idle_hours(transitions, period_start, period_end)
    build_periods(Array(transitions)).sum do |period|
      next 0.0 unless %i[pending on_hold].include?(status_role(period[:status]))

      owner_performance_overlap_hours(period, period_start, period_end)
    end
  end

  def owner_performance_overlap_hours(period, period_start, period_end)
    overlap_start = [period[:enter], period_start].compact.max
    overlap_end = [period[:exit], period_end].compact.min
    return 0.0 if overlap_start.blank? || overlap_end.blank? || overlap_end <= overlap_start

    (overlap_end - overlap_start) / 3600.0
  end

  def owner_performance_status_rows(issue_ids, transitions_by_issue, period_start, period_end)
    hours_by_status_and_issue = Hash.new { |hash, status| hash[status] = Hash.new(0.0) }
    visits_by_status = Hash.new(0)

    Array(issue_ids.to_a).each do |issue_id|
      build_periods(Array(transitions_by_issue[issue_id])).each do |period|
        hours = owner_performance_overlap_hours(period, period_start, period_end)
        next unless hours.positive?
        next if %i[done archived].include?(status_role(period[:status]))

        hours_by_status_and_issue[period[:status]][issue_id] += hours
        visits_by_status[period[:status]] += 1
      end
    end

    preferred_order = FLOW_STATUS_ORDER.each_with_index.to_h
    hours_by_status_and_issue.map do |status, issue_hours|
      {
        status: status,
        avg_hours: issue_hours.values.sum / issue_hours.size,
        visit_count: visits_by_status[status],
        issue_count: issue_hours.size,
        issue_ids: issue_hours.keys.sort
      }
    end.sort_by { |row| [preferred_order.fetch(row[:status], 999), row[:status].to_s.downcase] }
  end

  def owner_performance_rework_rows(rows, delivery_rows, issue_by_id, transitions_by_issue, entries, done_at_by_issue, period_start, period_end)
    audit_rows = []
    rework_rows = delivery_rows.filter_map do |delivery_row|
      source = rows[delivery_row[:owner_value].to_s.presence || '__unassigned__']
      next unless source && source[:metrics][:total_commitment].any?

      owner_value = delivery_row[:owner_value].to_s
      done_ids = source[:metrics][:done_committed]
      owner_entries = entries.select do |entry|
        done_ids.include?(entry.issue_id.to_i)
      end
      total_logged_hours = owner_entries.sum { |entry| entry.hours.to_f }
      estimated_rework_hours = 0.0

      owner_entries.each do |entry|
        issue = issue_by_id[entry.issue_id.to_i]
        next unless issue

        all_periods = build_periods(Array(transitions_by_issue[issue.id]))
        intervals = owner_performance_augmented_intervals(all_periods, tracker_family_for_issue(issue))
        clipped_intervals = intervals.filter_map do |interval|
          clipped = owner_performance_clip_interval(interval, period_start, period_end)
          clipped if clipped
        end
        day_start = entry.spent_on.beginning_of_day
        day_end = (entry.spent_on + 1).beginning_of_day
        matched = clipped_intervals.select do |interval|
          interval[:enter] < day_end && interval[:exit] > day_start
        end
        next if matched.empty?

        estimated_rework_hours += entry.hours.to_f
        matched_source_signatures = matched.map do |interval|
          [interval[:source_enter].to_f, interval[:source_exit].to_f, interval[:status].to_s]
        end.to_set
        mixed_stage_day = all_periods.any? do |period|
          next false unless period[:enter] < day_end && period[:exit] > day_start

          !matched_source_signatures.include?([period[:enter].to_f, period[:exit].to_f, period[:status].to_s])
        end
        boundary_day = matched.any? do |interval|
          last_active_date = (interval[:exit] - 0.000001).to_date
          interval[:enter].to_date == entry.spent_on || last_active_date == entry.spent_on
        end
        matched_interval_rows = matched.sort_by { |interval| [interval[:enter], interval[:exit], interval[:key].to_s] }.map do |interval|
          {
            code: interval[:key].to_s,
            stage: interval[:stage],
            enter: interval[:enter],
            exit: interval[:exit]
          }
        end

        audit_rows << {
          time_entry_id: entry.id,
          owner_id: delivery_row[:owner_id],
          owner: delivery_row[:owner],
          issue_id: issue.id,
          spent_on: entry.spent_on,
          hours: entry.hours.to_f,
          matched_stage_codes: matched.map { |interval| interval[:key].to_s }.uniq.sort,
          matched_stages: matched.map { |interval| interval[:stage] }.uniq.sort,
          matched_intervals: matched_interval_rows,
          interval_start: matched.map { |interval| interval[:enter] }.min,
          interval_end: matched.map { |interval| interval[:exit] }.max,
          boundary_day: boundary_day,
          mixed_stage_day: mixed_stage_day
        }
      end

      cycle_hours = done_ids.filter_map do |issue_id|
        issue = issue_by_id[issue_id]
        done_at = done_at_by_issue[issue_id]
        next unless issue && done_at

        owner_performance_cycle_hours(issue, transitions_by_issue[issue_id], done_at)
      end
      owner_return_events = source[:return_events].select { |event| done_ids.include?(event[:issue_id]) }
      returned_ids = owner_return_events.map { |event| event[:issue_id] }.uniq

      {
        owner_id: delivery_row[:owner_id],
        owner_value: delivery_row[:owner_value],
        owner: delivery_row[:owner],
        commitment: owner_performance_metric(source[:metrics][:total_commitment]),
        throughput: owner_performance_metric(done_ids),
        completion_rate: ratio(done_ids.size, source[:metrics][:total_commitment].size),
        avg_cycle_hours: cycle_hours.any? ? cycle_hours.sum / cycle_hours.size : 0.0,
        returned_tickets: owner_performance_metric(returned_ids),
        return_events: owner_return_events.size,
        return_issue_ids: returned_ids.sort,
        total_logged_hours: total_logged_hours,
        estimated_rework_hours: estimated_rework_hours,
        rework_rate: ratio(estimated_rework_hours, total_logged_hours),
        end_debt: owner_performance_metric(source[:metrics][:end_debt_total])
      }
    end

    [rework_rows, audit_rows.sort_by { |row| [row[:owner].to_s.downcase, row[:spent_on], row[:issue_id], row[:time_entry_id]] }]
  end

  def owner_performance_cycle_hours(issue, transitions, done_at)
    periods = build_periods(Array(transitions))
    start_at = periods.find do |period|
      status_role(period[:status]) == :in_progress && period[:enter] < done_at
    end&.dig(:enter)
    return unless start_at && start_at < done_at

    pause_roles = pause_roles_for_family(tracker_family_for_issue(issue))
    periods.sum do |period|
      next 0.0 if pause_roles.include?(status_role(period[:status]))

      owner_performance_overlap_hours(period, start_at, done_at)
    end
  end

  def owner_performance_augmented_intervals(periods, family_key)
    return [] unless %i[internal task].include?(family_key.to_sym)

    stages = owner_performance_logical_stage_periods(periods, family_key)
    in_progress_index = 0
    normal_feedback_seen = false
    augmented = []

    stages.each_with_index do |stage, index|
      role = stage[:role]
      next_role = stages[index + 1]&.dig(:role)
      key = nil

      if family_key.to_sym == :internal
        case role
        when :returned
          key = :D1aug
        when :in_progress
          in_progress_index += 1
          key = :D2aug if in_progress_index > 1
        when :feedback
          if next_role == :returned
            key = :D3aug
          elsif !%i[archived new].include?(next_role)
            if normal_feedback_seen
              key = :D3aug
            else
              normal_feedback_seen = true
            end
          end
        when :review
          key = :D4aug if next_role == :returned
        when :ready_merge
          key = :D5aug if next_role == :returned
        when :final_check
          key = :D6aug if next_role == :returned
        end
      else
        case role
        when :returned
          key = :DT1aug
        when :in_progress
          in_progress_index += 1
          key = :DT2aug if in_progress_index > 1
        when :feedback
          key = :DT3aug if next_role == :returned
        when :final_check
          key = :DT4aug if next_role == :returned
        end
      end

      next unless key

      stage[:source_periods].each do |period|
        augmented << period.merge(key: key, stage: owner_performance_augmented_stage_label(key))
      end
    end

    augmented
  end

  def owner_performance_logical_stage_periods(periods, family_key)
    pause_roles = pause_roles_for_family(family_key)
    stages = []

    periods.each do |period|
      role = status_role(period[:status])
      next if pause_roles.include?(role)
      next unless period_hours(period).positive?

      if stages.last && stages.last[:role] == role
        stages.last[:source_periods] << period.dup
        stages.last[:hours] += period_hours(period)
      else
        stages << {
          status: period[:status],
          role: role,
          hours: period_hours(period),
          source_periods: [period.dup]
        }
      end
    end

    stages
  end

  def owner_performance_augmented_stage_label(key)
    {
      D1aug: 'Returned wait',
      D2aug: 'Repeated development',
      D3aug: 'QA / feedback rework',
      D4aug: 'Review rework',
      D5aug: 'Merge rework',
      D6aug: 'Final-check rework',
      DT1aug: 'Returned wait',
      DT2aug: 'Repeated task work',
      DT3aug: 'Task feedback rework',
      DT4aug: 'Task final-check rework'
    }[key] || key.to_s
  end

  def owner_performance_clip_interval(interval, period_start, period_end)
    enter_at = [interval[:enter], period_start].compact.max
    exit_at = [interval[:exit], period_end].compact.min
    return if enter_at.blank? || exit_at.blank? || exit_at <= enter_at

    interval.merge(
      source_enter: interval[:enter],
      source_exit: interval[:exit],
      enter: enter_at,
      exit: exit_at
    )
  end

  def sort_owner_performance_delivery_rows(rows)
    sort_key = params[:owner_sort].to_s
    sort_key = 'total_commitment' unless OWNER_RETURN_SORTABLE_FIELDS.include?(sort_key)
    direction = owner_return_sort_direction(sort_key)

    rows.sort do |left, right|
      left_value = owner_performance_sort_value(left, sort_key)
      right_value = owner_performance_sort_value(right, sort_key)
      comparison = left_value <=> right_value
      comparison = -comparison if direction == 'desc'
      comparison.zero? ? (left[:owner].to_s.downcase <=> right[:owner].to_s.downcase) : comparison
    end
  end

  def owner_performance_sort_value(row, sort_key)
    return row.dig(sort_key.to_sym, :points).to_f if %w[committed_points completed_points].include?(sort_key)
    return row[:owner].to_s.downcase if sort_key == 'owner'
    return row[:ticket_share].to_f if sort_key == 'ticket_share'
    return row[:return_rate].to_f if sort_key == 'return_rate'
    return row[:debt_ratio].to_f if sort_key == 'debt_ratio'
    return row[:total_return_events].to_i if sort_key == 'total_return_events'
    return row[:returns].dig(sort_key.to_sym, :events).to_i if %w[r1 r2 r3 r4 r5].include?(sort_key)

    value = row[sort_key.to_sym]
    value.is_a?(Hash) ? value[:count].to_i : value.to_f
  end

  def empty_owner_performance_report(start_date, end_date)
    metric = -> { { count: 0, issue_ids: [] } }
    {
      period: { start: start_date, end: end_date, generated_at: Time.current },
      totals: {
        owner_count: 0,
        committed: metric.call,
        done_committed: metric.call,
        completion_rate: 0.0,
        returned_tickets: metric.call,
        return_events: 0,
        return_issue_ids: [],
        end_debt: metric.call
      },
      commitment: {
        beginning_paid_in_period: metric.call,
        beginning_paid_after_period: metric.call,
        beginning_still_open: metric.call,
        beginning_total: metric.call,
        new_commitment: metric.call,
        total_commitment: metric.call
      },
      activity: {
        spent_time_tickets: metric.call,
        additional_updated_tickets: metric.call,
        total_worked_tickets: metric.call
      },
      completion: {
        done_committed: metric.call,
        other_done: metric.call,
        total_done: metric.call,
        end_debt_now_paid: metric.call,
        end_debt_still_open: metric.call,
        end_debt_total: metric.call
      },
      delivery_rows: [],
      status_rows: [],
      no_update_rows: [],
      idle_rows: [],
      rework_rows: [],
      rework_audit_rows: [],
      return_event_rows: []
    }
  end

  def compute_qa_returns_report(issues_data)
    completed_items = issues_data.select { |item| %i[done archived].include?(status_role(item[:issue].status&.name)) }
    returned_items = issues_data.select { |item| item_total_returns(item).positive? }
    completed_returned_items = completed_items.select { |item| item_total_returns(item).positive? }
    completed_no_return_items = completed_items - completed_returned_items
    rework_rows = qa_rework_rows(issues_data)
    total_rework_hours = rework_rows.sum { |row| row[:hours].to_f }
    total_duration_hours = issues_data.sum { |item| item[:durations][:TOTAL].to_f }
    total_work_hours = [total_duration_hours - total_rework_hours, 0.0].max
    counter_rows = qa_counter_rows(issues_data)

    {
      totals: {
        issues: issues_data.size,
        done_tickets: completed_items.size,
        tickets_with_returns: returned_items.size,
        done_tickets_with_returns: completed_returned_items.size,
        done_tickets_without_returns: completed_no_return_items.size,
        return_events: counter_rows.sum { |row| row[:count].to_i },
        return_rate: ratio(completed_returned_items.size, completed_items.size),
        first_pass_rate: ratio(completed_no_return_items.size, completed_items.size),
        total_work_hours: total_work_hours,
        total_rework_hours: total_rework_hours,
        total_duration_hours: total_duration_hours,
        rework_ratio: ratio(total_rework_hours, total_duration_hours)
      },
      drilldowns: {
        done_tickets: completed_items.map { |item| item[:issue].id },
        tickets_with_returns: returned_items.map { |item| item[:issue].id },
        done_tickets_with_returns: completed_returned_items.map { |item| item[:issue].id },
        done_tickets_without_returns: completed_no_return_items.map { |item| item[:issue].id }
      },
      counter_rows: counter_rows,
      rework_rows: rework_rows,
      reason_rows: qa_return_reason_rows(returned_items),
      owner_rows: qa_return_owner_rows(issues_data),
      returned_ticket_rows: qa_returned_ticket_rows(returned_items)
    }
  end

  def qa_counter_rows(issues_data)
    qa_counter_definitions.map do |counter|
      {
        key: counter[:key],
        code: counter[:code],
        title: counter[:title],
        transition: counter[:transition],
        count: issues_data.sum { |item| item[:durations][counter[:key]].to_i },
        issue_ids: issues_data.select { |item| item[:durations][counter[:key]].to_i.positive? }
                              .map { |item| item[:issue].id }
      }
    end
  end

  def qa_counter_definitions
    [
      { key: :C1, code: 'R1', title: 'Function-Fail / Granular Error', transition: 'Feedback -> Returned' },
      { key: :C2, code: 'R2', title: 'Code Quality Fail', transition: 'Review -> Returned' },
      { key: :C3, code: 'R3', title: 'Merge Conflict Error', transition: 'Ready to Merge -> Returned' },
      { key: :C4, code: 'R4', title: 'E2E Fail / Side-Effect Error', transition: 'Final Check -> Returned' },
      { key: :C5, code: 'R5', title: 'Fail QA Pass', transition: 'Done / Closed -> Returned' }
    ]
  end

  def qa_rework_rows(issues_data)
    rows = [
      {
        key: :development,
        label: 'Development Rework',
        description: 'Wait/redo after return',
        keys_by_family: {
          internal: %i[D1aug D2aug],
          task: %i[DT1aug DT2aug]
        }
      },
      {
        key: :qa,
        label: 'QA / Feedback Rework',
        description: 'QA or feedback returned time',
        keys_by_family: {
          internal: %i[D3aug],
          task: %i[DT3aug]
        }
      },
      {
        key: :review,
        label: 'Review Rework',
        description: 'Review returned time',
        keys_by_family: {
          internal: %i[D4aug]
        }
      },
      {
        key: :integration,
        label: 'Merge / Final Check Rework',
        description: 'Integration and final-check returned time',
        keys_by_family: {
          internal: %i[D5aug D6aug],
          task: %i[DT4aug]
        }
      }
    ]

    rows.map do |row|
      keys_by_family = row[:keys_by_family]
      matched_items = issues_data.select do |item|
        Array(keys_by_family[item[:family_key]]).sum { |key| item[:durations][key].to_f }.positive?
      end
      hours = matched_items.sum { |item| Array(keys_by_family[item[:family_key]]).sum { |key| item[:durations][key].to_f } }

      row.merge(hours: hours, issue_ids: matched_items.map { |item| item[:issue].id })
    end
  end

  def qa_return_reason_rows(returned_items)
    counts = Hash.new(0)

    returned_items.each do |item|
      reason = item[:issue].custom_value_for(RETURN_REASON_CF_ID)&.value.presence || 'No Return Reason'
      counts[reason] += 1
    end

    total = counts.values.sum
    return [] if total.zero?

    counts.map do |reason, count|
      {
        reason: reason,
        count: count,
        percent: count.to_f / total.to_f,
        issue_ids: returned_items.select { |item| (item[:issue].custom_value_for(RETURN_REASON_CF_ID)&.value.presence || 'No Return Reason') == reason }
                                .map { |item| item[:issue].id }
      }
    end.sort_by { |row| [-row[:count], row[:reason].to_s.downcase] }
  end

  def qa_return_owner_rows(issues_data)
    issues_data.group_by { |item| ticket_owner_info(item[:issue]) }
               .map do |(owner_value, owner_name), owner_items|
      completed_items = owner_items.select { |item| %i[done archived].include?(status_role(item[:issue].status&.name)) }
      returned_items = owner_items.select { |item| item_total_returns(item).positive? }
      completed_returned_items = completed_items.select { |item| item_total_returns(item).positive? }
      reason_counts = returned_items.each_with_object(Hash.new(0)) do |item, counts|
        reason = item[:issue].custom_value_for(RETURN_REASON_CF_ID)&.value.presence || 'No Return Reason'
        counts[reason] += 1
      end
      top_reason, top_reason_count = reason_counts.max_by { |reason, count| [count, reason.to_s] }

      {
        owner_value: owner_value,
        owner: owner_name.presence || 'No Ticket Owner',
        done_tickets: completed_items.size,
        returned_tickets: returned_items.size,
        returned_done_tickets: completed_returned_items.size,
        return_rate: ratio(completed_returned_items.size, completed_items.size),
        return_events: returned_items.sum { |item| item_total_returns(item) },
        c1: returned_items.sum { |item| item[:durations][:C1].to_i },
        c2: returned_items.sum { |item| item[:durations][:C2].to_i },
        c3: returned_items.sum { |item| item[:durations][:C3].to_i },
        c4: returned_items.sum { |item| item[:durations][:C4].to_i },
        c5: returned_items.sum { |item| item[:durations][:C5].to_i },
        rework_hours: returned_items.sum { |item| qa_rework_hours_for_item(item) },
        top_reason: top_reason || '-',
        top_reason_count: top_reason_count.to_i,
        issue_ids: returned_items.map { |item| item[:issue].id }
      }
    end
               .select { |row| row[:returned_tickets].positive? || row[:return_events].positive? }
               .sort_by { |row| [-row[:return_events], -row[:returned_tickets], -row[:rework_hours], row[:owner].to_s.downcase] }
  end

  def qa_returned_ticket_rows(returned_items)
    returned_items.map do |item|
      issue = item[:issue]
      owner_value, owner_name = ticket_owner_info(issue)
      durations = item[:durations]
      rework_hours = qa_rework_hours_for_item(item)
      total_duration_hours = durations[:TOTAL].to_f
      work_hours = [total_duration_hours - rework_hours, 0.0].max

      {
        issue: issue,
        issue_id: issue.id,
        subject: issue.subject,
        tracker: issue.tracker&.name || '-',
        status: issue.status&.name || '-',
        owner_value: owner_value,
        owner: owner_name,
        return_reason: issue.custom_value_for(RETURN_REASON_CF_ID)&.value.presence || 'No Return Reason',
        c1: durations[:C1].to_i,
        c2: durations[:C2].to_i,
        c3: durations[:C3].to_i,
        c4: durations[:C4].to_i,
        c5: durations[:C5].to_i,
        total_returns: item_total_returns(item),
        work_hours: work_hours,
        rework_hours: rework_hours,
        total_duration_hours: total_duration_hours,
        rework_ratio: ratio(rework_hours, total_duration_hours),
        cycle_hours: completed_cycle_time_hours(item) || durations[:TOTAL].to_f
      }
    end.sort_by { |row| [-row[:total_returns], -row[:rework_hours], row[:issue_id]] }
  end

  def qa_rework_hours_for_item(item)
    qa_rework_rows([item]).sum { |row| row[:hours].to_f }
  end

  def item_total_returns(item)
    ALL_COUNTER_KEYS.sum { |key| item[:durations][key].to_i }
  end

  def completed_cycle_time_hours(item)
    issue = item[:issue]
    return unless %i[done archived].include?(status_role(issue.status&.name))

    cycle_time_hours_from_periods(item)
  end

  def cycle_time_hours_from_periods(item)
    periods = item[:durations][:periods] || []
    end_time = terminal_time_for_periods(periods)
    start_time = periods.find { |period| status_role(period[:status]) == :in_progress }&.dig(:enter)
    return unless start_time && end_time && start_time < end_time

    cycle_periods = periods.filter_map do |period|
      next if period[:enter].blank? || period[:exit].blank?
      next if period[:exit] <= start_time || period[:enter] >= end_time

      clipped = period.dup
      clipped[:enter] = [period[:enter], start_time].max
      clipped[:exit] = [period[:exit], end_time].min
      next if clipped[:exit] <= clipped[:enter]

      clipped
    end

    active_periods = remove_pause_time_from_periods(
      cycle_periods,
      pause_periods_for_summary(cycle_periods, item[:family_key])
    )
    active_periods.sum { |period| period_hours(period) }
  end

  def priority_performance_ticket?(issue)
    priority_name = issue.priority&.name.to_s.downcase
    priority_name.include?('urgent') || priority_name.include?('immediate')
  end

  def owner_return_sort_direction(sort_key)
    requested_dir = params[:owner_dir].to_s
    return requested_dir if %w[asc desc].include?(requested_dir)

    sort_key == 'owner' ? 'asc' : 'desc'
  end

  def ticket_owner_values_for_role(role_id)
    return nil if role_id.blank?

    @ticket_owner_values_for_role ||= {}
    @ticket_owner_values_for_role[role_id] ||= Member.joins(:member_roles)
                                                    .where(project_id: project_and_subproject_ids, member_roles: { role_id: role_id })
                                                    .distinct
                                                    .pluck(:user_id)
                                                    .compact
                                                    .map(&:to_s)
  end

  def locked_ticket_owner_value?(owner_value)
    return false if owner_value.blank?

    @locked_ticket_owner_value_cache ||= {}
    cache_key = owner_value.to_s
    return @locked_ticket_owner_value_cache[cache_key] if @locked_ticket_owner_value_cache.key?(cache_key)

    @locked_ticket_owner_value_cache[cache_key] = begin
      user = User.find_by(id: owner_value)
      if user.blank?
        false
      elsif user.respond_to?(:active?)
        !user.active?
      else
        user.status.to_i != Principal::STATUS_ACTIVE
      end
    end
  end

  def ticket_owner_info(issue)
    custom_value = issue.custom_value_for(TICKET_OWNER_CF_ID)
    raw_value = custom_value&.value.presence
    [raw_value, ticket_owner_display_name(raw_value, custom_value&.custom_field)]
  end

  def ticket_owner_estimation_hours(issue)
    raw_value = issue.custom_value_for(TICKET_OWNER_ESTIMATION_CF_ID)&.value
    return 0.0 if raw_value.blank?

    raw_value.to_s.tr(',', '.').to_f
  end

  def complexity_weight(issue)
    raw_value = issue.custom_value_for(COMPLEXITY_WEIGHT_CF_ID)&.value
    return 0.0 if raw_value.blank?

    raw_value.to_s.tr(',', '.').to_f
  end

  def ticket_owner_display_name(raw_value, custom_field = nil)
    return 'Unassigned' if raw_value.blank?

    field = custom_field || ticket_owner_custom_field
    field&.field_format == 'user' ? ticket_owner_user_name(raw_value) : raw_value
  end

  def ticket_owner_custom_field
    @ticket_owner_custom_field ||= CustomField.find_by(id: TICKET_OWNER_CF_ID)
  end

  def ticket_owner_user_name(raw_value)
    @ticket_owner_name_cache ||= {}
    @ticket_owner_name_cache[raw_value] ||= Principal.find_by(id: raw_value)&.name || raw_value
  end

  # ---------------------------------------------------------------
  # COMPUTE DURATIONS FOR A SINGLE ISSUE
  # ---------------------------------------------------------------
  def compute_issue_durations(issue)
    transitions = load_transitions(issue)[issue.id] || []
    calculate_durations_for_family(tracker_family_for_issue(issue), transitions)
  end

  # ---------------------------------------------------------------
  # CORE DURATION ALGORITHM
  # ---------------------------------------------------------------
  def calculate_durations_for_family(family_key, transitions)
    periods = build_periods(transitions)
    return empty_durations(periods: periods) if periods.empty?

    stage_periods = build_stage_periods(periods, family_key)

    durations =
      case family_key
      when :customer_support
        calculate_customer_support_durations(periods, stage_periods)
      when :task
        calculate_task_durations(periods, stage_periods)
      when :container
        calculate_container_durations(periods, stage_periods)
      else
        calculate_internal_durations(periods, stage_periods)
      end

    apply_return_counters(durations, family_key, transitions)
  end

  def apply_return_counters(durations, family_key, transitions)
    FAMILY_COUNTER_KEYS.fetch(family_key.to_sym, []).each { |key| durations[key] = 0 }
    cumulative_return_events(family_key, transitions).each { |event| durations[event[:counter_key]] += 1 }

    durations
  end

  def minimum_returns_param(value)
    text = value.to_s
    text.match?(/\A[0-9]+\z/) && text.to_i.positive? ? text.to_i : 3
  end

  def consecutive_return_rows(issues, transitions_by_issue)
    issues.filter_map do |issue|
      events = cumulative_return_events(tracker_family_for_issue(issue), transitions_by_issue[issue.id] || [])
      next if events.empty?

      counts = ALL_COUNTER_KEYS.each_with_object({}) do |key, result|
        result[key] = events.count { |event| event[:counter_key] == key }
      end
      {
        issue: issue,
        total_returns: events.size,
        counts: counts,
        latest_return_at: events.last[:changed_at],
        events: events
      }
    end.sort_by { |row| [-row[:total_returns], row[:issue].id] }
  end

  def consecutive_returns_report(issues, transitions_by_issue, minimum_returns)
    rows = consecutive_return_rows(issues, transitions_by_issue)
    { ticket_count: rows.size, rows: rows.select { |row| row[:total_returns] >= minimum_returns } }
  end

  def cumulative_return_events(family_key, transitions)
    TicketJourney::ReturnCount.events(family_key, transitions)
  end

  def calculate_internal_durations(periods, stage_periods)
    result = empty_durations(periods: periods)
    visits = visits_by_role(stage_periods)
    result[:ON_HOLD] = periods.select { |period| status_role(period[:status]) == :on_hold }.sum { |period| period_hours(period) }
    result[:PENDING] = periods.select { |period| status_role(period[:status]) == :pending }.sum { |period| period_hours(period) }

    stage_periods.each_with_index do |period, index|
      next_role = period_next_role(stage_periods, index)
      duration = period_hours(period)

      case status_role(period[:status])
      when :new
        result[:D0] += duration if next_role == :todo
        result[:D0aug] += duration if next_role == :archived
        result[:D7] += duration if next_role == :feedback
      when :feedback
        case next_role
        when :archived
          result[:D9] += duration
        when :new
          result[:D8] += duration
        when :returned
          result[:D3aug] += duration
        else
          if result[:D3].zero?
            result[:D3] += duration
          else
            result[:D3aug] += duration
          end
        end
      when :review
        result[:D4] += duration if next_role == :ready_merge
        result[:D4aug] += duration if next_role == :returned
      when :ready_merge
        result[:D5] += duration if next_role == :final_check
        result[:D5aug] += duration if next_role == :returned
      when :final_check
        result[:D6] += duration if next_role == :done
        result[:D6aug] += duration if next_role == :returned
      end
    end

    todo_visits = visits[:todo] || []
    returned_visits = visits[:returned] || []
    in_progress_visits = visits[:in_progress] || []

    result[:D1] = todo_visits.sum { |period| period_hours(period) }
    result[:D1aug] = returned_visits.sum { |period| period_hours(period) }
    result[:D2] = period_hours(in_progress_visits.first)
    result[:D2aug] = Array(in_progress_visits[1..]).sum { |period| period_hours(period) }

    stage_periods.each_cons(2) do |current_period, next_period|
      next unless status_role(next_period[:status]) == :returned

      case status_role(current_period[:status])
      when :feedback
        result[:C1] += 1
      when :review
        result[:C2] += 1
      when :ready_merge
        result[:C3] += 1
      when :final_check
        result[:C4] += 1
      end
    end

    total_keys = FAMILY_DURATION_KEYS[:internal] - %i[D0 D0aug]
    result[:TOTAL] = total_keys.sum { |key| result[key].to_f }
    result[:CALENDAR_TOTAL] = result[:TOTAL].to_f + result[:D0].to_f + result[:D0aug].to_f + result[:ON_HOLD].to_f + result[:PENDING].to_f
    result
  end

  def calculate_customer_support_durations(periods, stage_periods)
    result = empty_durations(periods: periods)
    result[:ON_HOLD] = periods.select { |period| status_role(period[:status]) == :on_hold }.sum { |period| period_hours(period) }

    stage_periods.each_with_index do |period, index|
      next_role = period_next_role(stage_periods, index)
      duration = period_hours(period)

      case status_role(period[:status])
      when :new
        result[:DC0] += duration if next_role == :review
        result[:DC1] += duration if next_role == :archived
      when :review
        result[:DC1] += duration if next_role == :archived
        result[:DC2] += duration if next_role == :feedback
        result[:DC3] += duration if next_role == :in_progress
        result[:DC4] += duration if next_role == :done
      when :feedback
        result[:DC5] += duration if next_role == :in_progress
        result[:DC6] += duration if next_role == :done
      when :in_progress
        result[:DC7] += duration if next_role == :done
      end
    end

    total_keys = FAMILY_DURATION_KEYS[:customer_support] - %i[DC0 DC1]
    result[:TOTAL] = total_keys.sum { |key| result[key].to_f }
    result[:CALENDAR_TOTAL] = result[:TOTAL].to_f + result[:DC0].to_f + result[:DC1].to_f + result[:ON_HOLD].to_f
    result
  end

  def calculate_task_durations(periods, stage_periods)
    result = empty_durations(periods: periods)
    visits = visits_by_role(stage_periods)
    result[:ON_HOLD] = periods.select { |period| status_role(period[:status]) == :on_hold }.sum { |period| period_hours(period) }
    result[:PENDING] = periods.select { |period| status_role(period[:status]) == :pending }.sum { |period| period_hours(period) }

    stage_periods.each_with_index do |period, index|
      next_role = period_next_role(stage_periods, index)
      duration = period_hours(period)

      case status_role(period[:status])
      when :new
        result[:DT0] += duration if next_role == :todo
      when :feedback
        result[:DT3] += duration if next_role == :final_check
        result[:DT3aug] += duration if next_role == :returned
      when :final_check
        result[:DT4] += duration if next_role == :done
        result[:DT4aug] += duration if next_role == :returned
      end
    end

    todo_visits = visits[:todo] || []
    returned_visits = visits[:returned] || []
    in_progress_visits = visits[:in_progress] || []

    result[:DT1] = todo_visits.sum { |period| period_hours(period) }
    result[:DT1aug] = returned_visits.sum { |period| period_hours(period) }
    result[:DT2] = period_hours(in_progress_visits.first)
    result[:DT2aug] = Array(in_progress_visits[1..]).sum { |period| period_hours(period) }

    stage_periods.each_cons(2) do |current_period, next_period|
      next unless status_role(next_period[:status]) == :returned

      case status_role(current_period[:status])
      when :feedback
        result[:C1] += 1
      when :final_check
        result[:C4] += 1
      end
    end

    total_keys = FAMILY_DURATION_KEYS[:task] - [:DT0]
    result[:TOTAL] = total_keys.sum { |key| result[key].to_f }
    result[:CALENDAR_TOTAL] = result[:TOTAL].to_f + result[:DT0].to_f + result[:ON_HOLD].to_f + result[:PENDING].to_f
    result
  end

  def calculate_container_durations(periods, stage_periods)
    result = empty_durations(periods: periods)
    result[:ON_HOLD] = periods.select { |period| status_role(period[:status]) == :on_hold }.sum { |period| period_hours(period) }
    result[:PENDING] = periods.select { |period| status_role(period[:status]) == :pending }.sum { |period| period_hours(period) }

    stage_periods.each_with_index do |period, index|
      next_role = period_next_role(stage_periods, index)
      duration = period_hours(period)

      case status_role(period[:status])
      when :new
        result[:DP0] += duration if next_role == :todo
      when :todo
        result[:DP1] += duration if next_role == :in_progress
      when :in_progress
        result[:DP2] += duration if next_role == :final_check
      when :final_check
        result[:DP3] += duration if next_role == :done
      end
    end

    total_keys = FAMILY_DURATION_KEYS[:container] - [:DP0]
    result[:TOTAL] = total_keys.sum { |key| result[key].to_f }
    result[:CALENDAR_TOTAL] = result[:TOTAL].to_f + result[:DP0].to_f + result[:ON_HOLD].to_f + result[:PENDING].to_f
    result
  end

  def build_periods(transitions)
    sorted = transitions.sort_by { |t| t[:changed_at] }
    periods = []

    sorted.each_with_index do |transition, index|
      status = transition[:to_status]
      next if status.nil?

      enter_time = transition[:changed_at]
      next_transition = sorted[index + 1]
      exit_time = next_transition ? next_transition[:changed_at] : Time.current

      periods << {
        status: status,
        enter: enter_time,
        exit: exit_time
      }
    end

    merged = []
    periods.each do |period|
      last = merged.last
      if last && last[:status] == period[:status]
        last[:exit] = period[:exit]
      else
        merged << period.dup
      end
    end

    merged
  end

  def visits_by_role(periods)
    visits = Hash.new { |hash, role| hash[role] = [] }

    periods.each do |period|
      visits[status_role(period[:status])] << period
    end

    visits
  end

  def build_stage_periods(periods, family_key)
    pause_roles = pause_roles_for_family(family_key)
    stage_periods = []

    periods.each do |period|
      role = status_role(period[:status])
      next if pause_roles.include?(role)

      duration = period_hours(period)
      next if duration <= 0

      if stage_periods.last && status_role(stage_periods.last[:status]) == role
        stage_periods.last[:hours] += duration
      else
        stage_periods << {
          status: period[:status],
          hours: duration
        }
      end
    end

    stage_periods
  end

  def pause_roles_for_family(family_key)
    roles = [:on_hold]
    roles << :pending unless family_key.to_sym == :customer_support
    roles
  end

  def period_next_role(periods, index)
    next_period = periods[index + 1]
    status_role(next_period&.dig(:status))
  end

  def period_hours(period)
    return period[:hours].to_f if period && period.key?(:hours)
    return 0.0 unless period && period[:enter] && period[:exit]

    [((period[:exit] - period[:enter]) / 3600.0), 0].max.round(2)
  end

  def load_assignment_periods(issue)
    journals = issue.journals.includes(:user, :details).order(:created_on)
    assignment_periods = []
    current_assignee = nil
    start_time = issue.created_on

    journals.each do |journal|
      journal.details.each do |detail|
        next unless detail.property == 'attr' && detail.prop_key == 'assigned_to_id'

        old_assignee = user_name_for_id(detail.old_value)
        new_assignee = user_name_for_id(detail.value)
        current_assignee ||= old_assignee || 'Unassigned'

        assignment_periods << {
          assignee: current_assignee,
          enter: start_time,
          exit: journal.created_on,
          changed_by: journal.user&.name
        }

        current_assignee = new_assignee || 'Unassigned'
        start_time = journal.created_on
      end
    end

    assignment_periods << {
      assignee: current_assignee || issue.assigned_to&.name || 'Unassigned',
      enter: start_time,
      exit: Time.current,
      changed_by: 'Current'
    }

    assignment_periods
  end

  def user_name_for_id(user_id)
    return nil if user_id.blank?

    User.find_by(id: user_id)&.name
  end

  def summarize_named_periods(periods, label_key)
    totals = Hash.new(0.0)
    counts = Hash.new(0)

    periods.each do |period|
      label = period[label_key].presence || 'Unknown'
      totals[label] += period_hours(period)
      counts[label] += 1
    end

    grand_total = totals.values.sum
    totals.map do |label, hours|
      {
        label: label,
        count: counts[label],
        hours: hours,
        percentage: grand_total.positive? ? ((hours / grand_total) * 100).round(1) : 0.0
      }
    end.sort_by { |row| [-row[:hours], row[:label].to_s.downcase] }
  end

  def terminal_time_for_periods(periods)
    terminal_period = periods.last
    return unless terminal_period && %i[done archived].include?(status_role(terminal_period[:status]))

    terminal_period[:enter]
  end

  def clipped_periods(periods, cutoff_time, exclude_terminal: false)
    return periods if cutoff_time.blank?

    periods.filter_map do |period|
      next if period[:enter].blank? || period[:enter] >= cutoff_time
      next if exclude_terminal && %i[done archived].include?(status_role(period[:status]))

      clipped = period.dup
      clipped[:exit] = [period[:exit], cutoff_time].compact.min
      next if clipped[:exit].blank? || clipped[:exit] <= clipped[:enter]

      clipped
    end
  end

  def pause_periods_for_summary(periods, family_key)
    pause_roles = pause_roles_for_family(family_key)

    periods.select { |period| pause_roles.include?(status_role(period[:status])) }
  end

  def remove_pause_time_from_periods(periods, pause_periods)
    return periods if pause_periods.blank?

    periods.filter_map do |period|
      active_hours = period_hours(period) - overlapping_hours(period, pause_periods)
      next if active_hours <= 0

      period.merge(hours: active_hours.round(2))
    end
  end

  def overlapping_hours(period, other_periods)
    other_periods.sum do |other_period|
      overlap_start = [period[:enter], other_period[:enter]].compact.max
      overlap_end = [period[:exit], other_period[:exit]].compact.min
      next 0.0 if overlap_start.blank? || overlap_end.blank? || overlap_end <= overlap_start

      ((overlap_end - overlap_start) / 3600.0).round(2)
    end
  end

  def sum_role_hours(visits, role)
    (visits[role] || []).sum { |period| period_hours(period) }
  end

  def empty_durations(periods: [])
    durations = ALL_DURATION_KEYS.each_with_object({ periods: periods }) do |key, hash|
      hash[key] = 0.0
    end
    ALL_COUNTER_KEYS.each { |key| durations[key] = 0 }
    durations
  end

  # ---------------------------------------------------------------
  # CSV GENERATION
  # ---------------------------------------------------------------
  def generate_csv(report_sections)
    require 'csv'

    CSV.generate(headers: false, encoding: 'UTF-8') do |csv|
      report_sections.each_with_index do |section, index|
        csv << [] unless index.zero?
        csv << [section[:label]]

        extra_fields = [:TOTAL, :ON_HOLD]
        extra_fields << :PENDING unless section[:family_key].to_sym == :customer_support
        value_fields = FAMILY_DURATION_KEYS.fetch(section[:family_key]) + extra_fields + [:CALENDAR_TOTAL] + FAMILY_COUNTER_KEYS.fetch(section[:family_key])
        csv << ['issue_id', 'subject', 'status', 'assignee', 'tracker', *value_fields.map { |field| csv_header_label_for(field) }, 'Lead Time', 'Peak', 'Bottleneck']

        section[:items].each do |item|
          issue = item[:issue]
          durations = item[:durations]

          csv << [
            issue.id,
            issue.subject,
            issue.status.name,
            issue.assigned_to&.name,
            issue.tracker&.name,
            *value_fields.map { |field| durations[field] || 0 },
            view_context.format_hours(item[:lead_time_hours]),
            view_context.peak_duration_label(durations, section[:family_key]),
            view_context.bottleneck_label(durations, section[:family_key])
          ]
        end
      end
    end
  end

  def csv_header_label_for(field)
    return 'On-Hold' if field == :ON_HOLD
    return 'Pending' if field == :PENDING
    return 'Cycle Total' if field == :TOTAL
    return 'Calendar Total' if field == :CALENDAR_TOTAL
    return field.to_s.sub(/\AC/, 'R') if ALL_COUNTER_KEYS.include?(field)

    field.to_s
  end
end
