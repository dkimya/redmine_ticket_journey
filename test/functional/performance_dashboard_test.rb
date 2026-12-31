require File.expand_path('../test_helper', __dir__)

class PerformanceDashboardTest < ActionController::TestCase
  tests PerformanceDashboardController
  fixtures :all

  setup do
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enabled_module_names = @project.enabled_module_names | ['ticket_journey']
    # These controller/render tests already supply synthetic snapshots. Keep
    # candidate SQL isolated here; real database coverage lives in scan_test.
    @controller.stubs(:live_candidate_filter_enabled?).returns(false)
    @controller.define_singleton_method(:candidate_issues) { |scope, owner_ids| scope }
    @controller.stubs(:discover_owner_ids).returns(Set['1', '2'])
  end

  test 'initial page renders filters without loading issues or calculating history' do
    Issue.expects(:visible).never
    TicketJourneyPerformance.expects(:snapshot).never
    TicketJourneyPerformance.expects(:calculate).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select '#owner_id'
    assert_select '.nodata', text: /Select a Ticket Owner/
    assert_select '.performance-card', count: 0
  end

  test 'invalid dates are rejected' do
    get :index, params: { project_id: @project.identifier, as_of: 'not-a-date' }
    assert_response 422
  end

  test 'Performance modes keep active branches and exclude all descendants of closed projects' do
    active = Project.create!(name: 'Active branch', identifier: 'active-performance-branch', parent: @project)
    active_leaf = Project.create!(name: 'Active leaf', identifier: 'active-performance-leaf', parent: active)
    closed = Project.create!(name: 'Closed branch', identifier: 'closed-performance-branch', parent: @project)
    closed_leaf = Project.create!(name: 'Active beneath closed', identifier: 'closed-performance-leaf', parent: closed)
    disabled = Project.create!(name: 'Dashboard disabled branch', identifier: 'disabled-performance-branch', parent: @project)
    enabled_leaf = Project.create!(name: 'Enabled beneath disabled', identifier: 'enabled-performance-leaf', parent: disabled)
    [active, active_leaf, closed, closed_leaf, enabled_leaf].each { |project| project.enabled_module_names |= ['ticket_journey'] }
    disabled.enabled_module_names -= ['ticket_journey']
    closed.update_column(:status, Project::STATUS_CLOSED)

    retained = [@project.id, active.id, active_leaf.id, enabled_leaf.id]
    modes = [{}, { dashboard_type: 'periodic' }, { ad_hoc: '1', rsd: '' }, { ad_hoc: '1' }]
    modes.each do |mode|
      get :index, params: { project_id: @project.identifier }.merge(mode)
      assert_response :success
      ids = @controller.send(:performance_project_ids).pluck(:id)
      assert_equal retained, retained & ids
      assert_empty [closed.id, closed_leaf.id, disabled.id] & ids
      assert_select '.performance-context', text: /subprojects outside closed branches/
    end

    get :index, params: { project_id: closed_leaf.identifier }
    assert_response :success
    assert_empty @controller.send(:performance_project_ids).pluck(:id)
  end

  test 'Ad-Hoc Live Tickets keeps query filters on the snapshot and its drill-down' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    Issue.stubs(:visible).returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    date = Date.current
    TicketJourneyPerformance.stubs(:snapshot).returns(
      { id: issue.id, owner_id: '1', status_name: 'In Progress', open: true, done: false,
        due: date + 1, weight: 2.0, missing_weight: false, delivered_at: nil, started: true })
    report = { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601 }
    get :index, params: report.merge(metric: 'open')
    assert_response :success
    regular = @controller.instance_variable_get(:@matching_issue_ids)
    assert_equal [issue.id], regular

    ad_hoc = report.merge(ad_hoc: '1', dashboard_type: 'live')
    get :index, params: ad_hoc.merge(metric: 'open')
    assert_response :success
    assert_equal regular, @controller.instance_variable_get(:@matching_issue_ids)

    filtered = ad_hoc.merge(f: ['subject'], op: { subject: '~' }, v: { subject: ['zz-ad-hoc-no-such-subject'] })
    get :index, params: filtered.merge(metric: 'open')
    assert_response :success
    assert_empty @controller.instance_variable_get(:@matching_issue_ids)
    assert_select 'form input[name="v[subject][]"][value="zz-ad-hoc-no-such-subject"]'

    issue.tracker.update!(name: 'Sprint')
    get :index, params: report.merge(metric: 'open')
    assert_response :success
    assert_empty @controller.instance_variable_get(:@matching_issue_ids)

    get :index, params: ad_hoc.merge(metric: 'open')
    assert_response :success
    assert_equal [issue.id], @controller.instance_variable_get(:@matching_issue_ids)

    sprint = ad_hoc.merge(f: ['tracker_id'], op: { tracker_id: '=' }, v: { tracker_id: [issue.tracker_id.to_s] })
    get :index, params: sprint.merge(metric: 'open')
    assert_response :success
    assert_equal [issue.id], @controller.instance_variable_get(:@matching_issue_ids)

    get :index, params: sprint.merge(metric: 'open', op: { tracker_id: '!' })
    assert_response :success
    assert_empty @controller.instance_variable_get(:@matching_issue_ids)
  end

  test 'Ad-Hoc section links keep the date-driven mode and native issue filters' do
    context = { project_id: @project.identifier, ad_hoc: '1',
      f: ['subject'], op: { subject: '~' }, v: { subject: ['Ad-Hoc example'] } }
    get :index, params: context
    assert_response :success
    assert_select '#query_form input[name="rsd"][value=?]', Date.current.beginning_of_month.iso8601
    assert_select '#query_form input[name="red"][value=?][required]', Date.current.iso8601
    assert_select '#query_form input[name="rsd"][required]', count: 0

    get :index, params: context.merge(tab: 'time', rsd: '', red: '2026-11-30')
    assert_response :success
    assert_template :time
    assert_select '.performance-header p', text: /Live Snapshot as of/
    assert_select '.performance-tabs a', count: 4 do |links|
      links.each do |link|
        query = Rack::Utils.parse_nested_query(URI.parse(link['href']).query)
        assert_equal '', query['rsd']
        assert_equal '2026-11-30', query['red']
        assert_equal ['Ad-Hoc example'], query.dig('v', 'subject')
      end
    end

    get :index, params: context.merge(tab: 'returns', rsd: '2026-11-01', red: '2026-11-30')
    assert_response :success
    assert_template :periodic_returns
  end

  test 'initial live Time page renders filters without issue or time scans' do
    Issue.expects(:visible).never
    TimeEntry.expects(:visible).never
    TicketJourneyPerformance.expects(:history_for).never
    get :index, params: { project_id: @project.identifier, tab: 'time', as_of: Date.current.iso8601 }
    assert_response :success
    assert_select '.nodata', text: /Select a Ticket Owner/
    assert_select '.performance-tabs a[aria-current="page"]', text: 'Time'
    assert_select '.performance-tabs a[aria-current="page"] .performance-tab-planned', count: 0
    assert_select 'input[name="tab"][value="time"]'
    assert_select '.performance-time-productivity', count: 0
  end

  test 'weekly hours honor User field visibility and disclose default fallback' do
    field = stub(visible?: false)
    UserCustomField.stubs(:find_by).returns(field)
    User.current = User.find(2)
    @controller.instance_variable_set(:@settings, { 'performance_weekly_hours_field_id' => '99' })
    @controller.instance_variable_set(:@calendar, TicketJourney::WorkingCalendar.new({}))
    @controller.instance_variable_set(:@time_owner_hours, {})
    @controller.instance_variable_set(:@time_hours_fallback, Set.new)
    field.expects(:id).never
    assert_equal 8.0, @controller.send(:time_daily_hours, '1')
    assert_includes @controller.instance_variable_get(:@time_hours_fallback), '1'
  ensure
    User.current = nil
  end

  test 'Time productivity rejects a month outside the five completed month ends before scanning' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier, owner_id: '1', tab: 'time',
      as_of: '2026-10-21', metric: 'time_delivered', time_month: '2026-10-31' }
    assert_response :not_found
  end

  test 'Live Time filters both activity charts on the same delivered points' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    development = TimeEntryActivity.create!(name: 'Development for productivity')
    testing = TimeEntryActivity.create!(name: 'Testing for productivity')
    date = Date.new(2026, 10, 21)
    delivery = Date.new(2026, 9, 30)
    issue.update_columns(created_on: (delivery - 7).beginning_of_day)
    Issue.stubs(:visible).returns(Issue.where(id: issue.id))
    TicketJourneyPerformance.stubs(:batch_field_values).returns({ issue.id => [stub(custom_field: stub(id: 57), value: '1')] })
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1', status_name: 'Done / Closed',
      open: false, done: true, due: delivery, weight: 8.0, missing_weight: false, delivered_at: delivery, started: true })
    TicketJourneyPerformanceTime.stubs(:hours_for).returns({ issue.id => [
      [delivery, 2.0, development.name, development.id], [delivery, 3.0, testing.name, testing.id]
    ] })

    report = { project_id: @project.identifier, owner_id: '1', tab: 'time', as_of: date.iso8601,
      filter_productivity_activities: '1', productivity_activity_view: 'owner-productivity-activities' }
    get :index, params: report.merge(productivity_activity_ids: [development.id])

    assert_response :success
    assert_select '#owner-productivity-activities[open]', count: 1
    assert_select '.performance-productivity-activities circle[aria-label$="4 points/h"]', count: 2
    assert_select ".performance-productivity-activities input[value='#{development.id}'][checked]", count: 2
    assert_select ".performance-productivity-activities input[value='#{testing.id}'][checked]", count: 0
    assert_select '.performance-time-productivity > svg circle[aria-label*="1.600 points/hour"]', count: 1
    assert_select '.performance-productivity-activities button[type="button"][data-productivity-activity-selection="all"]', text: 'Select all', count: 2
    assert_select '.performance-productivity-activities button[type="button"][data-productivity-activity-selection="none"]', text: 'Select none', count: 2
    activity_ids = css_select('#owner-productivity-activities input[type="checkbox"]').map { |input| input['value'] }

    get :index, params: report.merge(productivity_activity_ids: activity_ids)
    assert_response :success
    assert_select '.performance-productivity-activities circle[aria-label$="1.6 points/h"]', count: 2

    get :index, params: report
    assert_response :success
    assert_select '.performance-productivity-activities input[type="checkbox"][checked]', count: 0
    assert_select '.performance-productivity-activities circle', count: 0
  end

  test 'live Time renders paired hours, monthly productivity and exact exclusion drill down' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    date = Date.new(2026, 10, 21)
    issue.update_columns(created_on: (date - 7).beginning_of_day)
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    TicketJourneyPerformance.stubs(:batch_field_values).returns({ issue.id => [stub(custom_field: stub(id: 57), value: '1')] })
    Issue.any_instance.stubs(:start_date).returns(nil)
    snapshot = { id: issue.id, owner_id: '1', status_name: 'In Progress', open: true,
      done: false, due: date + 2, weight: 8.0, missing_weight: false,
      delivered_at: nil, started: true }
    TicketJourneyPerformance.stubs(:snapshot).returns(snapshot)
    TicketJourneyPerformanceTime.stubs(:hours_for).returns({ issue.id => [[date, 3.0]] })
    get :index, params: { project_id: @project.identifier, owner_id: '1', tab: 'time', as_of: date.iso8601 }
    assert_response :success
    assert_select '.performance-time-productivity .performance-trend-values tbody tr', count: 5
    assert_select '.performance-time-cards', count: 2
    assert_select '.performance-time-owner-trends .performance-time-owner-chart', count: 3
    assert_select '.performance-time-owner-chart svg', count: 3
    assert_select '.performance-time-owner-chart [data-leaderboard-toggle]', count: 3
    assert_select '.performance-time-owner-chart tbody tr', count: 15
    assert_select 'details.performance-productivity-activities > summary', text: 'Points per hour by activity', count: 2
    assert_select 'details.performance-productivity-activities[open]', count: 0
    assert_select '.performance-owner-change-note', count: 1
    assert_select '.performance-header p', text: /Open ticket time analysis/
    assert_select '.performance-header p', text: /Planned report/, count: 0
    assert_select '.performance-time-performance h4', text: 'Within deadline', count: 2
    assert_select '.performance-time-performance h4', text: 'Overdue', count: 2
    assert_select 'details.performance-management-legend[open]', count: 0
    assert_select 'details.performance-management-legend caption', text: 'Management interpretation', count: 1
    assert_select '.performance-management-assessments tbody tr', count: 4
    assert_select '.performance-variance-examples tbody tr', count: 5
    assert_select '.performance-variance-example.performance-return-warning', text: '−5%', count: 1
    assert_select '.performance-variance-example.performance-return-negative', text: '−20%', count: 1
    assert_select '.performance-effort-variance dt', text: 'Ticket Effort Variance %'
    assert_select '.performance-owner-time .performance-effort-variance dt', text: 'Owner Effort Variance %'
    assert_select '.performance-time-performance .performance-effort-variance p', text: 'Red cutoff: −10%', count: 2
    assert_select 'h4', text: 'Time Difference'
    assert_select '.performance-effort-variance strong', text: 'N/A'
    assert_select '.performance-effort-variance-calculation', count: 0
    assert_select '.performance-effort-variance a', text: '0 of 1 active tickets qualify'
    assert_select '.performance-time-deadline a', text: '0 of 1 active tickets overdue', count: 2
    assert_select '.performance-time-deadline dt', text: 'Delivery status', count: 2
    assert_select '.performance-time-deadline.performance-return-negative', count: 0
    assert_equal 1, @controller.instance_variable_get(:@time_report)[:sets]['time_sv_excluded'].size
    TicketJourneyPerformanceTime.expects(:add_productivity!).never
    get :index, params: { project_id: @project.identifier, owner_id: '1', tab: 'time', as_of: date.iso8601, metric: 'time_sv_excluded' }
    assert_response :success
    assert_select '.performance-time-details tbody tr', count: 1
    assert_select '.performance-time-details td', text: /Set Start Date/
    assert_select 'input[name="tab"][value="time"]'
    assert_nil @controller.instance_variable_get(:@time_trend)
  end

  test 'Ad-Hoc Live Time excludes overdue tickets from both variances and retains drill-down context' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    date = Date.new(2026, 12, 10)
    Issue.stubs(:visible).returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    Issue.any_instance.stubs(:start_date).returns(date - 7)
    Issue.any_instance.stubs(:due_date).returns(date)
    Issue.any_instance.stubs(:estimated_hours).returns(8.0)
    TicketJourneyPerformanceTime.stubs(:hours_for).returns({ issue.id => [[date, 5.0]] })
    TicketJourneyPerformance.stubs(:snapshot).returns(
      { id: issue.id, owner_id: '1', status_name: 'In Progress', open: true, done: false,
        due: date, weight: 2.0, missing_weight: false, delivered_at: nil, started: true })
    context = { project_id: @project.identifier, owner_id: '1', tab: 'time', ad_hoc: '1', rsd: '', red: date.iso8601,
      f: ['subject'], op: { subject: '~' }, v: { subject: [issue.subject] } }
    get :index, params: context
    assert_response :success
    assert_select '.performance-effort-variance strong', text: '37.5%'
    assert_select '.performance-effort-variance-calculation', text: '(8 h planned − 5 h logged) ÷ 8 h planned'
    assert_select '.performance-effort-variance .performance-tip[title]', count: 1
    assert_select '.performance-effort-variance a', text: '1 of 1 active tickets qualify' do |links|
      query = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_equal 'time_sv', query['metric']
      assert_equal [issue.subject], query.dig('v', 'subject')
    end
    assert_select '.performance-time-deadline a', text: 'Due on report date (1)'

    get :index, params: context.merge(metric: 'time_sv')
    assert_response :success
    assert_select '.performance-time-details th', text: 'Schedule elapsed'
    assert_select '.performance-time-details td', text: '100%'

    overdue_context = context.merge(red: (date + 1).iso8601)
    get :index, params: overdue_context
    assert_response :success
    assert_select '.performance-effort-variance strong', text: 'N/A', count: 2
    assert_equal 8.0, @controller.instance_variable_get(:@time_report)[:estimate]
    assert_equal 5.0, @controller.instance_variable_get(:@time_report)[:active_spent]
    assert_select '.performance-time-deadline p', text: /100% of active tickets/
    assert_select '.performance-time-deadline.performance-return-negative a', text: '1 of 1 active tickets overdue' do |links|
      query = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_equal 'time_overdue', query['metric']
      assert_equal '1', query['owner_id']
      assert_equal '', query['rsd']
      assert_equal (date + 1).iso8601, query['red']
      assert_equal [issue.subject], query.dig('v', 'subject')
    end

    get :index, params: overdue_context.merge(metric: 'time_overdue')
    assert_response :success
    assert_equal [issue.id], @controller.instance_variable_get(:@matching_issue_ids)
    assert_select '.performance-time-details tbody tr', count: 1
    assert_select '.performance-time-details th', text: 'Days overdue'
    assert_select '.performance-time-details td', text: '1'

    live = { project_id: @project.identifier, owner_id: '1', tab: 'time' }
    get :index, params: live.merge(as_of: (date - 1).iso8601)
    assert_response :success
    assert_select '.performance-planned-effort summary', text: 'How planned effort was calculated', count: 2
    assert_select '.performance-effort-variance > p', text: /Schedule elapsed %.*working days from Start Date through the report date/, count: 2
    assert_select '.performance-planned-effort th', text: 'Ticket count', count: 2
    assert_select '.performance-planned-effort th', text: 'Combined PM estimate'
    assert_select '.performance-planned-effort th', text: 'Combined owner estimate'
    assert_select '.performance-planned-effort td', text: '8 h'
    assert_select '.performance-planned-effort a', text: 'View per-ticket calculation', count: 2

    get :index, params: live.merge(as_of: date.iso8601)
    assert_response :success
    assert_select '.performance-time-deadline.performance-return-negative a', text: '1 of 1 active tickets overdue', count: 2
    assert_select '.performance-time-deadline .performance-variance-value', text: 'Deadline missed', count: 2
    assert_select '.performance-time-deadline p', text: /Oldest 0 days/
  end

  test 'Tickets trend uses current owner at each month end and skips trend work on drill down' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    date = Date.new(2026, 10, 21)
    dates = TicketJourneyPerformance.completed_month_ends(date)
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    base = { id: issue.id, owner_id: '1', status_name: 'In Progress', open: true, done: false,
      due: dates.first, weight: 8.0, missing_weight: false, delivered_at: nil, started: true }
    dates.each_with_index do |day, index|
      snapshot = base.merge(owner_id: '1', done: index == 1,
        delivered_at: index == 1 ? day.beginning_of_month : nil,
        status_name: index == 1 ? 'Done / Closed' : 'In Progress')
      TicketJourneyPerformance.stubs(:snapshot).with { |_candidate, at, *rest| at == day }.returns(snapshot)
    end
    TicketJourneyPerformance.stubs(:snapshot).with { |_candidate, at, *rest| at == date }.returns(base)
    TicketJourneyPerformance.expects(:history_for).with([issue.id], dates.first.beginning_of_month - 1, include_return_reason: false).returns({})
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601 }
    assert_response :success
    trend = @controller.instance_variable_get(:@delivery_trend)
    assert_equal [1, 1, 1, 1, 1], trend.map { |point| point[:due] }
    assert_equal [0.0, 100.0, 0.0, 0.0, 0.0], trend.map { |point| point[:count_ratio] }
    assert_select '.performance-delivery-trend svg', count: 1
    assert_select '.performance-delivery-trend .performance-trend-target-line', count: 1
    assert_select '.performance-monthly-delivery-trend svg', count: 2
    assert_select '.performance-monthly-delivery-trend [data-leaderboard-toggle]', count: 0
    assert_select '.performance-monthly-delivery-trend tbody tr', count: 5
    assert_in_delta 1.0, trend[1][:monthly_count], 0.0001
    assert_in_delta 8.0, trend[1][:monthly_weight], 0.0001
    assert_select '.performance-delivery-trend tbody tr', count: 5
    TicketJourneyPerformance.expects(:history_for).with([issue.id], date, include_return_reason: false).returns({})
    TicketJourneyPerformance.expects(:add_delivery_trend_row!).never
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601, metric: 'due' }
    assert_response :success
    assert_select '.performance-delivery-trend', count: 0
    assert_select '.performance-monthly-delivery-trend', count: 0
    assert_nil @controller.instance_variable_get(:@delivery_trend)
  end

  test 'owner change note counts distinct tickets and audit shows changes rather than current-owner matches' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    date = Date.new(2026, 10, 21)
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '2', status_name: 'In Progress',
      open: true, done: false, due: nil, weight: 5.0, missing_weight: false, delivered_at: nil, started: true })
    history = [1, 2].map do |id|
      TicketJourneyPerformance::HistoryJournal.new(id, Date.new(2026, 5, 15).in_time_zone + id.hours, [
        TicketJourneyPerformance::HistoryDetail.new('cf', '57', id == 1 ? '1' : '2', id == 1 ? '2' : '1', id)
      ])
    end
    TicketJourneyPerformance.stubs(:history_for).returns({ issue.id => history })
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601 }
    assert_response :success
    assert_select '.performance-owner-change-note', text: /1 ticket\(s\) had Ticket Owner changes/
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601, tab: 'returns' }
    assert_response :success
    assert_select '.performance-owner-change-note', text: /1 ticket\(s\) had Ticket Owner changes/
    TicketJourneyPerformance.expects(:snapshot).never
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601, metric: 'owner_changes' }
    assert_response :success
    assert_select 'tbody tr', count: 1
    assert_select 'tbody li', count: 2
    assert_select 'a[href=?]', issue_path(issue.id), text: "##{issue.id}"
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601, metric: 'owner_changes', tab: 'returns' }
    assert_response :success
    assert_select 'tbody li', count: 2
    assert_select 'a[href=?]', performance_dashboard_path(@project, owner_id: '1', as_of: date.iso8601, tab: 'returns'), text: /Back to Performance/
  end

  test 'owner change audit remains available with explicit zero count on both dashboards' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:history_for).returns({})
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1', status_name: 'In Progress',
      open: true, done: false, due: nil, weight: 5.0, missing_weight: false, delivered_at: nil, started: true })
    %w[tickets returns].each do |tab|
      get :index, params: { project_id: @project.identifier, owner_id: '1', tab: tab }
      assert_response :success
      assert_select '.performance-owner-change-note', text: /0 ticket\(s\) had Ticket Owner changes/
      assert_select '.performance-owner-change-note a[href=?]', performance_dashboard_path(@project, owner_id: '1', as_of: Date.current.iso8601, tab: tab, metric: 'owner_changes')
      get :index, params: { project_id: @project.identifier, owner_id: '1', tab: tab, metric: 'owner_changes' }
      assert_response :success
      assert_select '.nodata', text: 'No matching owner changes.'
    end
  end

  test 'Returns initial page is live without scanning issues before Apply' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier, tab: 'returns' }
    assert_response :success
    assert_select '.performance-header h2', text: 'Performance Results — Returns'
    assert_select '.performance-planned-section', count: 0
    assert_select '.nodata', text: /No return report has been calculated/
    assert_select 'input[name="tab"][value="returns"]'
    assert_select '.performance-leaderboard', count: 0
  end

  test 'multi owner leaderboards compare actual points and raw return ratios before team results' do
    User.find(2).update_column(:status, Principal::STATUS_ACTIVE)
    issues = [Issue.find(1), Issue.find(2)]
    issues.each { |issue| issue.update_columns(project_id: @project.id, tracker_id: issues.first.tracker_id) }
    issues.first.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issues.map(&:id)))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:history_for).returns({})
    Setting.plugin_redmine_ticket_journey = { 'performance_weight_field_id' => '101' }
    @controller.stubs(:monthly_target).with('101', User.find(1)).returns(160.0)
    @controller.stubs(:monthly_target).with('101', User.find(2)).returns(200.0)
    rows = issues.each_with_index.map do |issue, index|
      row = { id: issue.id, owner_id: (index + 1).to_s, status_name: 'Done / Closed', open: false, done: true,
        due: nil, weight: (index + 1) * 5.0, missing_weight: false, started: true,
        delivered_at: Date.current.beginning_of_month - 1 }
      TicketJourneyPerformance.stubs(:snapshot).with { |candidate, *rest| candidate.id == issue.id }.returns(row)
      row
    end
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'] }
    assert_response :success
    assert_select '.performance-leaderboard', count: 1
    assert_select '.performance-leaderboard [data-leaderboard-toggle]', count: 2
    assert_select '.performance-monthly-delivery-trend [data-performance-leaderboard]', count: 2 do |charts|
      charts.each do |chart|
        assert_select chart, '[data-leaderboard-toggle][aria-pressed="true"]', count: 2
        assert_select chart, 'g[data-leaderboard-series] circle', count: 10
        assert_select chart, 'g.performance-trend-series:not([data-leaderboard-series]) circle', count: 5
      end
    end
    assert_select '.performance-leaderboard > .performance-trend-values tbody tr', count: 12
    assert_select '.performance-leaderboard-report-segment', count: 2
    assert_select '.performance-leaderboard-report-month .performance-report-month-owner', count: 2
    assert_select '.performance-leaderboard-report-month svg .performance-report-month-column', count: 2
    assert_select '.performance-leaderboard-report-month svg .performance-report-month-target', count: 2
    entries = @controller.instance_variable_get(:@leaderboard_entries).to_h { |entry| [entry[:owner].id, entry[:points]] }
    assert_equal 5.0, entries[1].last[:delivered_weight]
    assert_equal 10.0, entries[2].last[:delivered_weight]
    assert_select '[data-target-value="160"]', count: 1
    assert_select '[data-target-value="200"]', count: 1
    assert_select '.performance-leaderboard-owner-label small', text: '(target: 160)', count: 1
    assert_select '.performance-leaderboard-owner-label small', text: '(target: 200)', count: 1
    assert_select '.performance-leaderboard-threshold', count: 0
    assert_equal entries.values.sum { |points| points.last[:delivered_weight] }, @controller.instance_variable_get(:@delivery_trend).last[:delivered_weight]
    assert_operator @response.body.index('performance-comparison'), :<, @response.body.index('performance-leaderboard')
    assert_operator @response.body.index('performance-leaderboard'), :<, @response.body.index('Combined Results for selected owners (team)')
    styles = css_select('.performance-leaderboard [data-leaderboard-series]').map { |element| [element['data-leaderboard-series'], element['style']] }.to_h
    @controller.stubs(:monthly_target).with('101', User.find(2)).returns(160.0)
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'] }
    assert_response :success
    assert_select '.performance-leaderboard-target', count: 1
    assert_select '.performance-leaderboard-report-month svg .performance-report-month-target', count: 1
    assert_equal ['1', '2'], css_select('[data-leaderboard-target]').first['data-target-owners'].split(',').sort
    @controller.stubs(:monthly_target).with('101', User.find(2)).returns(nil)
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'] }
    assert_response :success
    assert_select '[data-target-value="160"]', count: 1
    assert_select '[data-target-value="200"]', count: 0
    assert_select '.performance-leaderboard-owner-label small', text: '(target unavailable)', count: 1
    issues.each_with_index do |issue, index|
      TicketJourneyPerformance.stubs(:snapshot).with { |candidate, *rest| candidate.id == issue.id }.returns(rows[index].merge(open: true, done: false, status_name: 'In Progress'))
      events = Array.new(index.zero? ? 2 : 1) { |n| { at: (Date.current.beginning_of_month << 5).in_time_zone, repeat: false, merge_conflict: n == 1 } }
      TicketJourneyPerformanceReturns.stubs(:events_for).with { |candidate, *rest| candidate.id == issue.id }.returns(events)
    end
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'], tab: 'returns' }
    assert_response :success
    entries = @controller.instance_variable_get(:@leaderboard_entries).to_h { |entry| [entry[:owner].id, entry[:points]] }
    assert_equal 2.0, entries[1].last[:ratio]
    assert_equal 1.0, entries[2].last[:ratio]
    assert_equal 1.5, @controller.instance_variable_get(:@return_trend).last[:ratio]
    assert_equal styles, css_select('[data-leaderboard-series]').map { |element| [element['data-leaderboard-series'], element['style']] }.to_h
    assert_select '.performance-leaderboard tbody tr', count: 10
    assert_select '.performance-leaderboard-report-month', count: 0
    assert_select '.performance-leaderboard-threshold', count: 0
    assert_select '.performance-leaderboard-target', count: 0
  end

  test 'Returns comparison chart and audit drill down share exact historical population' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1', status_name: 'Pending',
      open: true, due: nil, weight: 5.0, missing_weight: false })
    events = [false, true, true].each_with_index.map do |repeat, index|
      { journal_id: index + 1, at: Time.current - index.hours, from_status: 'Feedback', reason: 'Bug', repeat: repeat, merge_conflict: false }
    end
    TicketJourneyPerformanceReturns.stubs(:events_for).returns(events)
    first_month_end = TicketJourneyPerformanceReturns.trend_points(Date.current).first[:date]
    TicketJourneyPerformance.expects(:history_for).with([issue.id], first_month_end.beginning_of_month - 1, include_return_reason: true).returns({})
    get :index, params: { project_id: @project.identifier, tab: 'returns', owner_id: '1' }
    assert_response :success
    assert_select '.performance-return-owner-row', count: 1
    assert_select '.performance-return-distributions .performance-donut', count: 2
    assert_select '.performance-return-value', text: '3', count: 1
    assert_select '.performance-return-value', text: '300%', count: 1
    assert_select '.performance-return-trend svg', count: 1
    assert_select '.performance-trend-values tbody tr', count: 5
    assert_operator @response.body.index('performance-return-ratios'), :<, @response.body.index('performance-return-trend')
    assert_operator @response.body.index('Developer comparison'), :<, @response.body.index('Combined Results')
    TicketJourneyPerformance.expects(:history_for).with([issue.id], Date.current, include_return_reason: true).returns({})
    TicketJourneyPerformanceReturns.expects(:accumulate_trend!).never
    get :index, params: { project_id: @project.identifier, tab: 'returns', owner_id: '1', metric: 'repeats_2' }
    assert_response :success
    assert_select '.performance-return-ticket', count: 1
    assert_select '.performance-return-trend', count: 0
    assert_select 'li', text: /Consecutive repeat/, count: 2
    assert_select 'a[href=?]', performance_dashboard_path(@project, owner_id: '1', as_of: Date.current.iso8601, tab: 'returns'), text: /Back to Performance Returns/
  end

  test 'Returns has separate metric whitelist and uses existing dashboard authorization' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier, tab: 'returns', metric: 'done' }
    assert_response :not_found
    @request.session[:user_id] = 2
    Role.all.each do |role|
      role.permissions = role.permissions - [:view_performance_dashboard]
      role.save!
    end
    get :index, params: { project_id: @project.identifier, tab: 'returns' }
    assert_response :forbidden
  end

  test 'unknown performance tab is rejected before report scans' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier, tab: 'unknown' }
    assert_response :not_found
  end

  test 'performance permissions enforce exact levels for sections and direct drill-downs' do
    actor = User.find(2)
    actor.update!(status: Principal::STATUS_ACTIVE)
    role = Role.create!(name: 'Performance review',
      permissions: [:view_issues, :view_performance_time_level_2, :view_performance_ad_hoc, :view_performance_live])
    member = Member.find_or_initialize_by(project: @project, user: actor)
    member.role_ids = [role.id]
    member.save!
    @request.session[:user_id] = actor.id
    context = { project_id: @project.identifier, tab: 'time' }

    get :index, params: context.except(:tab)
    assert_response :success
    assert_select '.performance-tabs a', text: 'Time', count: 1
    assert_select '.performance-tabs a', text: 'Tickets', count: 0
    get :index, params: context.merge(tab: 'tickets')
    assert_response :forbidden

    Issue.stubs(:visible).returns(Issue.none)
    get :index, params: context.merge(metric: 'time_due_today', owner_id: actor.id)
    assert_response :success
    assert_select 'h2', text: 'Active Tickets Due Today'
    assert_select '.performance-time-performance', count: 0

    get :index, params: context.merge(owner_id: actor.id)
    assert_response :success
    assert_select 'h3', text: /Age Distribution/, count: 0

    Issue.expects(:visible).never
    get :index, params: context.merge(metric: 'time_sv', owner_id: actor.id)
    assert_response :forbidden

    # A caller cannot choose Periodic permission rules and pass Live dates
    # to the same Ad-Hoc request.
    settings = Setting.plugin_redmine_ticket_journey.merge('performance_detail_levels' => {
      'time.live.time_due_today' => '3', 'time.periodic.ticket_cost' => '1'
    })
    Setting.plugin_redmine_ticket_journey = settings
    get :index, params: context.merge(ad_hoc: '1', dashboard_type: 'periodic', rsd: '', metric: 'time_due_today')
    assert_response :forbidden
  end

  test 'Ad-Hoc permission gates navigation and saved requests separately from tab access' do
    actor = User.find(2)
    actor.update!(status: Principal::STATUS_ACTIVE)
    role = Role.create!(name: 'Time viewer',
      permissions: [:view_issues, :view_performance_time_level_1, :view_performance_live, :view_performance_periodic])
    member = Member.find_or_initialize_by(project: @project, user: actor)
    member.role_ids = [role.id]
    member.save!
    @request.session[:user_id] = actor.id
    context = { project_id: @project.identifier, tab: 'time' }
    Issue.expects(:visible).never

    [{}, { dashboard_type: 'periodic' }].each do |mode|
      get :index, params: context.merge(mode)
      assert_response :success
      assert_select '.performance-type-tabs a', text: 'Ad-Hoc Report', count: 0
    end
    get :index, params: context.merge(ad_hoc: '1', rsd: '', metric: 'time_due_today')
    assert_response :forbidden

    role.add_permission!(:view_performance_ad_hoc)
    get :index, params: context.merge(ad_hoc: '1', rsd: '')
    assert_response :success
    assert_select '.performance-type-tabs a[aria-current="page"]', text: 'Ad-Hoc Report'
    get :index, params: context.merge(ad_hoc: '1', tab: 'qa')
    assert_response :forbidden
    get :index, params: context.merge(ad_hoc: '1', rsd: '', metric: 'time_due_today')
    assert_response :forbidden
  end

  test 'Performance section permissions block direct mode and QA drill-down links' do
    actor = User.find(2)
    actor.update!(status: Principal::STATUS_ACTIVE)
    role = Role.create!(name: 'Periodic reviewer', permissions: %i[view_issues view_performance_periodic
      view_performance_time_level_1 view_performance_qa_level_2])
    member = Member.find_or_initialize_by(project: @project, user: actor)
    member.role_ids = [role.id]
    member.save!
    @request.session[:user_id] = actor.id
    context = { project_id: @project.identifier }

    get :index, params: context
    assert_redirected_to performance_dashboard_path(@project, dashboard_type: 'periodic')
    get :index, params: context.merge(dashboard_type: 'periodic', tab: 'time')
    assert_response :success
    assert_select '.performance-type-tabs a', text: 'Live Dashboard', count: 0
    assert_select '.performance-tabs a', text: 'QA / Testers', count: 0
    get :index, params: context.merge(tab: 'time', metric: 'time_due_today')
    assert_response :forbidden
    get :index, params: context.merge(dashboard_type: 'periodic', tab: 'qa', qa_detail: 'tickets', calculate: '1')
    assert_response :forbidden
  end

  test 'periodic navigation is above the title and retains context without running reports' do
    Issue.expects(:visible).never
    TicketJourneyPerformance.expects(:calculate).never
    get :index, params: { project_id: @project.identifier, dashboard_type: 'periodic', tab: 'time',
                          as_of: Date.current.iso8601 }
    retained = @controller.instance_variable_get(:@selected_owner_ids)
    assert_response :success
    assert_select '.performance-header > .performance-navigation', count: 1
    assert_select '.performance-type-tabs a[aria-current="page"]', text: /Periodic Report/
    assert_select '.performance-header h2', text: 'Periodic Performance — Time'
    assert_select 'input[name="dashboard_type"][value="periodic"]'
    assert_select '.performance-planned-section', count: 0
    assert_select '.nodata', text: /does not scan/
    assert_select 'input[type="date"][name="rsd"][value=?]', Date.current.beginning_of_month.iso8601
    assert_select 'input[type="date"][name="red"][value=?]', Date.current.iso8601
    assert_select 'input[type="date"][name="as_of"]', count: 0
    assert_operator @response.body.index('aria-label="Dashboard type"'), :<, @response.body.index('aria-label="Report section"')
    assert_operator @response.body.index('aria-label="Report section"'), :<, @response.body.index('<h2>')
    assert_select '.performance-tabs a', count: 3 do |links|
      links.each do |link|
        context = Rack::Utils.parse_nested_query(URI.parse(link['href']).query)
        assert_equal 'periodic', context['dashboard_type']
        assert_equal retained, Array(context['owner_ids'] || context['owner_id']).reject(&:blank?)
        assert_equal Date.current.iso8601, context['as_of']
        assert_equal Date.current.beginning_of_month.iso8601, context['rsd']
        assert_equal Date.current.iso8601, context['red']
      end
    end
    assert_select '.performance-type-tabs a', count: 2 do |links|
      live = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_nil live['dashboard_type']
      assert_equal 'time', live['tab']
      assert_equal retained, Array(live['owner_ids'] || live['owner_id']).reject(&:blank?)
    end
  end

  test 'periodic initial date range survives section navigation without scans' do
    Issue.expects(:visible).never
    TicketJourneyPerformance.expects(:calculate).never
    first_day = Date.current.beginning_of_month << 1
    last_day = Date.current.beginning_of_month - 1
    get :index, params: { project_id: @project.identifier, dashboard_type: 'periodic', tab: 'time',
                          rsd: first_day.iso8601, red: last_day.iso8601 }
    retained = @controller.instance_variable_get(:@selected_owner_ids)
    assert_response :success
    assert_select 'form.performance-filters' do
      assert_select 'input[name="rsd"][value=?]', first_day.iso8601
      assert_select 'input[name="red"][value=?]', last_day.iso8601
      assert_select 'input[name="dashboard_type"][value="periodic"]'
      assert_select 'select[name="owner_ids[]"] option[selected]', count: retained.size
    end
    assert_select '.performance-tabs a', count: 3 do |links|
      links.each do |link|
        context = Rack::Utils.parse_nested_query(URI.parse(link['href']).query)
        assert_equal first_day.iso8601, context['rsd']
        assert_equal last_day.iso8601, context['red']
        assert_equal retained, Array(context['owner_ids'] || context['owner_id']).reject(&:blank?)
      end
    end
    assert_select '.performance-type-tabs a', count: 2 do |links|
      live = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_nil live['rsd']
      assert_nil live['red']
      assert_equal Date.current.iso8601, live['as_of']
    end
  end

  test 'invalid periodic dates are rejected before issue scans' do
    Issue.expects(:visible).never
    today = Date.current
    [
      { rsd: 'invalid' },
      { red: '2026-02-30' },
      { rsd: today.iso8601, red: (today - 1).iso8601 },
      { red: (today + 1).iso8601 }
    ].each do |dates|
      get :index, params: { project_id: @project.identifier, dashboard_type: 'periodic' }.merge(dates)
      assert_response 422
    end
  end

  test 'periodic single day and explicit RED default are accepted without scans' do
    Issue.expects(:visible).never
    last_day = Date.current.beginning_of_month - 1
    get :index, params: { project_id: @project.identifier, dashboard_type: 'periodic', red: last_day.iso8601 }
    assert_response :success
    assert_select 'input[name="rsd"][value=?]', last_day.beginning_of_month.iso8601
    get :index, params: { project_id: @project.identifier, dashboard_type: 'periodic',
                          rsd: last_day.iso8601, red: last_day.iso8601 }
    assert_response :success
    assert_select 'input[name="rsd"][value=?]', last_day.iso8601
    assert_select 'input[name="red"][value=?]', last_day.iso8601
  end

  test 'live filters keep As of Date and omit periodic date inputs' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select 'input[type="date"][name="as_of"]', count: 1
    assert_select 'input[name="rsd"]', count: 0
    assert_select 'input[name="red"]', count: 0
  end

  test 'unknown dashboard category is rejected before report scans' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier, dashboard_type: 'unknown' }
    assert_response :not_found
  end

  test 'inactive project members do not appear on initial owner selector' do
    user = User.find(2)
    Member.create!(project: @project, principal: user, roles: [Role.find(1)]) unless Member.exists?(project_id: @project.id, user_id: user.id)
    user.update_column(:status, Principal::STATUS_LOCKED)
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select '#owner_id option[value=?]', user.id.to_s, count: 0
  end

  test 'inactive owner links work without adding the owner to the dropdown' do
    user = User.find(2)
    user.update_column(:status, Principal::STATUS_LOCKED)
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: user.id.to_s, status_name: 'In Progress',
      due: Date.current - 30, open: true, done: false, started: true,
      delivered_at: nil, weight: 5.0, missing_weight: false })
    [nil, 'open'].each do |metric|
      get :index, params: { project_id: @project.identifier, owner_id: user.id, metric: metric, as_of: (Date.current - 30).iso8601 }
      assert_response :success
      assert_select '#owner_id option[value=?]', user.id.to_s, count: 0
      if metric
        assert_select 'tbody tr.performance-ticket-row', count: 1
      else
        assert_select '.performance-card', count: 4
        assert_select 'p', text: /Showing report for.*inactive/
      end
    end
  end

  test 'selected owner renders metrics and missing configuration explanations' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1',
      due: Date.current, open: true, done: false, started: false,
      delivered_at: nil, weight: 5.0, missing_weight: false })
    Setting.plugin_redmine_ticket_journey = { 'performance_start_date' => '', 'performance_count_field_id' => '', 'performance_weight_field_id' => '' }
    get :index, params: { project_id: @project.identifier, owner_id: '1' }
    assert_response :success
    assert_select '.performance-card', count: 4
    assert_select '.performance-card-0 .performance-secondary', text: /Stopped:/
    assert_select '.performance-card-0 a[href*="metric=stopped"]', count: 1
    assert_select '.performance-ratios .performance-metric p', text: /Minimum Threshold: 93%/, count: 2
    assert_select '.performance-unavailable', text: /Average: 0/, count: 2
    assert_select '.performance-monthly p', text: /Last 3 completed months:/, count: 2
    Setting.plugin_redmine_ticket_journey = { 'performance_delivery_target' => '92.5' }
    get :index, params: { project_id: @project.identifier, owner_id: '1' }
    assert_response :success
    assert_select '.performance-ratios .performance-metric p', text: /Minimum Threshold: 92.5%/, count: 2
  end

  test 'new and on hold are absent from dashboard open totals and matching drill downs' do
    issues = [Issue.find(1), Issue.find(2), Issue.find(3)]
    issues.each { |issue| issue.update_columns(project_id: @project.id, tracker_id: issues.first.tracker_id) }
    issues.first.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issues.map(&:id)))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    issues.each_with_index do |issue, index|
      TicketJourneyPerformance.stubs(:snapshot).with { |candidate, *rest| candidate.id == issue.id }.returns({
        id: issue.id, owner_id: '1', status_name: %w[New On-Hold Pending][index], due: Date.current,
        open: true, done: false, started: false, delivered_at: nil,
        weight: [100.0, 200.0, 8.0][index], missing_weight: false
      })
    end
    get :index, params: { project_id: @project.identifier, owner_id: '1' }
    assert_response :success
    assert_select '.performance-card-0 .performance-value', text: '1'
    assert_select '.performance-card-0 .performance-weight', text: '8'
    assert_select '.performance-card-0 .performance-secondary', text: /Stopped: 1/
    %w[open stopped due_soon].each do |metric|
      get :index, params: { project_id: @project.identifier, owner_id: '1', metric: metric }
      assert_response :success
      assert_select 'tr.performance-ticket-row', count: 1
      assert_select 'tr.performance-ticket-row a[href=?]', issue_path(issues.last), text: "##{issues.last.id}"
    end
    get :index, params: { project_id: @project.identifier, owner_id: '1', metric: 'due' }
    assert_response :success
    assert_select 'tr.performance-ticket-row', count: 3
  end

  test 'future dates are rejected' do
    get :index, params: { project_id: @project.identifier, as_of: (Date.current + 1).iso8601 }
    assert_response 422
  end

  test 'unknown drill down is rejected before loading issues' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier, metric: 'arbitrary' }
    assert_response :not_found
  end

  test 'drill down uses snapshot status and preserves filters in return link' do
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    date = Date.current - 2
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1', status_name: 'Historical Review',
      due: date - 1, open: true, done: false, started: true,
      delivered_at: nil, weight: 5.0, missing_weight: false })
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601, metric: 'started' }
    assert_response :success
    assert_select 'tbody tr.performance-ticket-row', count: 1
    assert_select 'td', text: 'Historical Review'
    assert_select 'tr.group', count: 0
    assert_select '.performance-list-options', count: 1
    assert_select 'thead a[href*="sort=due"]', count: 1
    assert_select 'a[href=?]', issue_path(issue), text: "##{issue.id}"
    assert_select 'a[href=?]', performance_dashboard_path(@project, owner_id: 1, as_of: date.iso8601), text: /Back to Performance/
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601,
                          metric: 'started', group_by: 'project', detail_options: '1',
                          detail_columns: ['status', 'not_a_column'] }
    assert_response :success
    assert_select 'tr.group th[colspan="2"]', text: /1 tickets/
    assert_select 'table.list thead th', count: 2
    assert_select 'table.list thead th', text: /Status \(as of date\)/
    assert_select 'thead a[href*="sort=status"]' do |links|
      context = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_equal 'project', context['group_by']
      assert_equal ['id', 'status'], context['detail_columns']
      assert_nil context['page']
    end
    issue.update_column(:estimated_hours, 12.5)
    TimeEntry.expects(:visible).with { |user| user.id == 1 }.returns(TimeEntry.none)
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601,
                          metric: 'started', detail_options: '1',
                          detail_columns: %w[priority subject estimate spent status] }
    assert_response :success
    assert_select 'table.list thead th', count: 6
    assert_select 'table.list thead th', text: 'Title / Subject (current)'
    assert_select 'table.list tbody td', text: issue.priority.name
    assert_select 'table.list tbody td', text: '12.50 h'
    assert_select 'table.list tbody td', text: '0.00 h'
    assert_select 'table.list tbody td', text: 'Historical Review'
  end

  test 'drill down cannot disclose an owner without visible matching issues' do
    @controller.stubs(:discover_owner_ids).returns(Set.new)
    User.find(2).update_column(:status, Principal::STATUS_LOCKED)
    Issue.expects(:visible).returns(Issue.none)
    get :index, params: { project_id: @project.identifier, owner_id: '2', metric: 'open' }
    assert_response :not_found
  end

  test 'monthly contributor drill down displays the fixed completed-month range' do
    date = Date.current
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1',
      status_name: 'Done / Closed', due: date, open: false, done: true, started: true,
      delivered_at: date.beginning_of_month - 1, weight: 9.0, missing_weight: false })
    get :index, params: { project_id: @project.identifier, owner_id: '1', as_of: date.iso8601, metric: 'delivered_weight' }
    assert_response :success
    assert_select 'tbody tr.performance-ticket-row', count: 1
    assert_select 'p', text: /Monthly contributors from #{Regexp.escape(@controller.view_context.format_date(date.beginning_of_month << 3))} through #{Regexp.escape(@controller.view_context.format_date(date.beginning_of_month - 1))}/
    assert_select 'p', text: /divides these totals by 3, including zero-delivery months/
  end

  test 'multi owner table precedes aggregated charts and combined drill down preserves owners' do
    User.find(2).update_column(:status, Principal::STATUS_ACTIVE)
    issues = [Issue.find(1), Issue.find(2)]
    issues.each { |issue| issue.update_columns(project_id: @project.id, tracker_id: issues.first.tracker_id) }
    issues.first.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issues.map(&:id)))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    issues.each_with_index do |issue, index|
      TicketJourneyPerformance.stubs(:snapshot).with { |candidate, *rest| candidate.id == issue.id }.returns({
        id: issue.id, owner_id: (index + 1).to_s, status_name: 'In Progress',
        due: Date.current + (index.zero? ? -1 : 1), open: true, done: false, started: true,
        delivered_at: nil, weight: (index + 1) * 5.0, missing_weight: false
      })
    end
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2', '1'] }
    assert_response :success
    assert_select 'details.performance-comparison[open]', count: 1
    assert_select '.performance-comparison tbody tr', count: 2
    assert_select '.performance-comparison tfoot td:first-of-type', text: '2'
    assert_select '.performance-card-0 .performance-value', text: '2'
    assert_operator @response.body.index('performance-comparison'), :<, @response.body.index('Combined Results for selected owners (team)')
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'], metric: 'open', sort: 'weight', direction: 'desc' }
    assert_response :success
    assert_select 'tr.performance-ticket-row', count: 2
    assert_select 'a', text: 'Open matching tickets in Issues (current values)' do |links|
      native_params = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_equal issues.map(&:id).sort, native_params.dig('v', 'issue_id').first.split(',').map(&:to_i).sort
      assert_equal '*', native_params.dig('op', 'status_id')
      assert_equal '', native_params['group_by']
    end
    assert_select 'a[href=?]', performance_dashboard_path(@project, owner_ids: ['1', '2'], as_of: Date.current.iso8601), text: /Back to Performance/
  end

  test 'monthly targets reject private fields for non administrators' do
    user = User.find(2)
    User.stubs(:current).returns(user)
    field = stub(field_format: 'int', visible?: false)
    UserCustomField.expects(:find_by).with(id: 100).returns(field)
    assert_nil @controller.send(:monthly_target, '100')
  end

  test 'monthly targets read each owner value while reusing field metadata' do
    field = stub(id: 100, field_format: 'float', visible?: true)
    UserCustomField.expects(:find_by).with(id: 100).once.returns(field)
    first = stub('first owner')
    second = stub('second owner')
    first.expects(:custom_value_for).with(100).returns(stub(value: '10'))
    second.expects(:custom_value_for).with(100).returns(stub(value: '20'))
    assert_equal 10.0, @controller.send(:monthly_target, '100', first)
    assert_equal 20.0, @controller.send(:monthly_target, '100', second)
  end

  test 'combined monthly view compares per owner actuals with mean targets and retains contributors' do
    User.find(2).update_column(:status, Principal::STATUS_ACTIVE)
    owners = [User.find(1), User.find(2)]
    issues = [Issue.find(1), Issue.find(2)]
    issues.each { |issue| issue.update_columns(project_id: @project.id, tracker_id: issues.first.tracker_id) }
    issues.first.tracker.update!(name: 'Bug')
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issues.map(&:id)))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    issues.each_with_index do |issue, index|
      TicketJourneyPerformance.stubs(:snapshot).with { |candidate, *rest| candidate.id == issue.id }.returns({
        id: issue.id, owner_id: '1', status_name: 'Done / Closed', due: Date.current,
        open: false, done: true, started: true, delivered_at: Date.current.beginning_of_month - 1,
        weight: (index + 1) * 6.0, missing_weight: false
      })
    end
    # Owner 2 has zero deliveries and must still count in actual/target means.
    Setting.plugin_redmine_ticket_journey = { 'performance_count_field_id' => '100', 'performance_weight_field_id' => '101' }
    owners.each_with_index do |owner, index|
      @controller.stubs(:monthly_target).with('100', owner).returns((index + 1) * 10.0)
      @controller.stubs(:monthly_target).with('101', owner).returns((index + 1) * 8.0)
    end
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2', '1'] }
    assert_response :success
    report = @controller.instance_variable_get(:@report)
    assert_in_delta 1.0 / 3, report[:monthly_count], 0.0001
    assert_equal 3.0, report[:monthly_weight]
    assert_equal [15.0, 12.0], @controller.instance_variable_get(:@targets)
    assert_equal 2, report[:detail_sets]['delivered'].size
    assert_select '.performance-monthly', text: /Per owner · 2 selected owners/, count: 2
    @controller.stubs(:monthly_target).with('101', owners.last).returns(nil)
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'] }
    assert_response :success
    assert_equal [15.0, nil], @controller.instance_variable_get(:@targets)
    assert_select '.performance-monthly', text: /1 selected owner\(s\).*#{Regexp.escape(owners.last.name)}/, count: 1
    get :index, params: { project_id: @project.identifier, owner_ids: ['1', '2'], metric: 'delivered_weight' }
    assert_response :success
    assert_select 'tr.performance-ticket-row', count: 2
    assert_select 'p', text: /then by 2 selected owner\(s\) for per-owner actuals/
  end

  test 'hierarchy includes grandchildren but excludes unrelated and invisible projects' do
    root = Project.create!(name: 'Performance root', identifier: 'performance-root', is_public: true)
    child = Project.create!(name: 'Performance child', identifier: 'performance-child', parent: root, is_public: true)
    grandchild = Project.create!(name: 'Performance grandchild', identifier: 'performance-grandchild', parent: child, is_public: true)
    hidden = Project.create!(name: 'Performance hidden', identifier: 'performance-hidden', parent: root, is_public: false)
    outsider = Project.create!(name: 'Performance outside', identifier: 'performance-outside', is_public: true)
    [root, child, grandchild, hidden, outsider].each { |project| project.enabled_module_names |= ['ticket_journey'] }
    @controller.instance_variable_set(:@project, root.reload)
    User.stubs(:current).returns(User.anonymous)
    ids = @controller.send(:performance_project_ids).pluck(:id)
    assert_equal [root.id, child.id, grandchild.id].sort, ids.sort
    assert_not_includes ids, hidden.id
    assert_not_includes ids, outsider.id
  end

  test 'parent drill down includes nested project ticket and project link exactly once' do
    child = Project.create!(name: 'Performance child', identifier: 'performance-test-child', parent: @project)
    grandchild = Project.create!(name: 'Performance nested', identifier: 'performance-test-nested', parent: child)
    [child, grandchild].each { |project| project.enabled_module_names |= ['ticket_journey'] }
    issue = Issue.find(1)
    issue.tracker.update!(name: 'Bug')
    issue.update_columns(project_id: grandchild.id)
    Issue.expects(:visible).at_least_once.returns(Issue.where(id: issue.id))
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: 57), value: '1')])
    TicketJourneyPerformance.stubs(:snapshot).returns({ id: issue.id, owner_id: '1', status_name: 'In Progress',
      due: Date.current, open: true, done: false, started: true,
      delivered_at: nil, weight: 5.0, missing_weight: false })
    get :index, params: { project_id: @project.identifier, owner_id: '1', metric: 'open' }
    assert_response :success
    assert_select 'tbody tr.performance-ticket-row', count: 1
    assert_select 'a[href=?]', project_path(grandchild), text: grandchild.name
    assert_select 'a[href=?]', issue_path(issue), count: 1
  end

  test 'initial selector includes a child-only member once without scanning issues' do
    child = Project.create!(name: 'Performance member child', identifier: 'performance-member-child', parent: @project)
    child.enabled_module_names |= ['ticket_journey']
    user = User.find(2)
    Member.where(project_id: @project.id, user_id: user.id).destroy_all
    Member.create!(project: child, principal: user, roles: [Role.find(1)])
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select '#owner_id option[value=?]', user.id.to_s, count: 1
  end
end
