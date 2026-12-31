require File.expand_path('../test_helper', __dir__)

class DeveloperAwardTest < ActionController::TestCase
  tests PerformanceDashboardController
  fixtures :all

  setup do
    @project = Project.find(1)
    @project.enabled_module_names |= ['ticket_journey']
    @actor = User.find(2)
    @actor.update!(status: Principal::STATUS_ACTIVE)
    @role = Role.create!(name: 'Award review', permissions: [:view_issues, :view_time_entries,
      :view_performance_periodic,
      :view_performance_tickets_level_1, :view_performance_tickets_level_2, :view_performance_tickets_level_3,
      :view_performance_returns_level_1, :view_performance_returns_level_2, :view_performance_returns_level_3,
      :view_performance_time_level_1, :view_performance_time_level_2, :view_performance_time_level_3])
    member = Member.find_or_initialize_by(project: @project, user: @actor)
    member.role_ids = [@role.id]
    member.save!
    @request.session[:user_id] = @actor.id
    Setting.plugin_redmine_ticket_journey = {}
  end

  test 'ordinary performance access never grants confidential report or CSV' do
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select 'a', text: 'Developer of the Month', count: 0
    get :developer_award, params: { project_id: @project.identifier }
    assert_response :forbidden
    get :developer_award, params: { project_id: @project.identifier, owner_ids: [@actor.id], format: 'csv' }
    assert_response :forbidden
    post :developer_award_resolution, params: { project_id: @project.identifier, owner_ids: [@actor.id] }
    assert_response :forbidden
  end

  test 'view-only reviewer cannot write decisions and management alone cannot open award' do
    Issue.expects(:visible).never
    @role.update!(permissions: @role.permissions | [:view_developer_of_the_month])
    post :developer_award_resolution, params: { project_id: @project.identifier, month: '2020-01', owner_ids: [@actor.id] }
    assert_response :forbidden
    @role.update!(permissions: (@role.permissions - [:view_developer_of_the_month]) | [:manage_developer_award_decisions])
    post :developer_award_resolution, params: { project_id: @project.identifier, month: '2020-01', owner_ids: [@actor.id] }
    assert_response :forbidden
  end

  test 'authorized reviewer sees one award link within Performance dashboard navigation' do
    @role.update!(permissions: @role.permissions | [:view_developer_of_the_month])
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select '.performance-type-tabs a', text: 'Developer of the Month', count: 1
    assert_select 'a', text: 'Developer of the Month', count: 1
    menu_names = Redmine::MenuManager.items(:project_menu).children.map(&:name)
    assert_includes menu_names, :performance_dashboard
    assert_not_includes menu_names, :developer_of_the_month
  end

  test 'opt-in permission allows initial page but rejects current month and does not scan' do
    @role.update!(permissions: @role.permissions | [:view_developer_of_the_month])
    Issue.expects(:visible).never
    TicketJourneyPeriodicTime.expects(:load_hours).never
    get :developer_award, params: { project_id: @project.identifier }
    assert_response :success
    assert_select 'h2', text: /Developer of the Month/
    assert_select '.performance-type-tabs a[href=?]', performance_dashboard_path(@project, dashboard_type: 'periodic'), text: 'Back to Performance Dashboards', count: 1
    assert_select '.performance-type-tabs .is-active[aria-current="page"]', text: 'Developer of the Month', count: 1
    assert_select 'form#developer-award-form[method=get]' do
      assert_select 'input[name=month][data-developer-award-month]'
      assert_select 'select[name="owner_ids[]"][multiple][data-developer-award-roster]'
      assert_select 'input[type=submit][value=Apply][data-developer-award-url]'
      assert_select '[data-report-refresh-status]', count: 1
      assert_select '[data-developer-award-error]', count: 1
    end
    assert_includes @response.headers['Cache-Control'], 'no-store'
    get :developer_award, params: { project_id: @project.identifier, month: Date.current.strftime('%Y-%m') }
    assert_response 422
  end

  test 'award grant does not override configured source comparison permissions' do
    @role.permissions = [:view_issues, :view_developer_of_the_month, :view_performance_tickets_level_1]
    @role.save!
    Issue.expects(:visible).never
    get :index, params: { project_id: @project.identifier }
    assert_response :success
    assert_select 'a', text: 'Developer of the Month', count: 0
    get :developer_award, params: { project_id: @project.identifier }
    assert_response :forbidden
  end

  test 'V10HA preview uses fixed policy and cannot submit a review decision' do
    @role.update!(permissions: @role.permissions | [:view_developer_of_the_month, :manage_developer_award_decisions])
    Issue.expects(:visible).never
    get :developer_award, params: { project_id: @project.identifier, policy: 'V10HA' }
    assert_response :success
    assert_select '.periodic-provisional', text: /V10HA acceptance preview/
    assert_select 'select[name=policy] option[selected][value=V10HA]'
    assert_equal 93, @controller.instance_variable_get(:@award_config)['award_delivery_limit']
    assert_not @controller.instance_variable_get(:@award_can_manage)
    assert_no_difference 'TicketJourneyAwardDecision.count' do
      post :developer_award_resolution, params: { project_id: @project.identifier, month: '2020-01', policy: 'V10HA', owner_ids: [@actor.id] }
      assert_response :forbidden
    end
  end

  test 'V10HA verifies actual scoped issue coverage and returns only project diagnostics' do
    @role.update!(issues_visibility: 'default')
    issue = Issue.where(project_id: @project.id).first!
    tracker_name = TicketJourneyPerformance::TRACKERS.first
    tracker = Tracker.find_by(name: tracker_name) || issue.tracker
    tracker.update!(name: tracker_name) unless tracker.name == tracker_name
    issue.update_columns(tracker_id: tracker.id, created_on: Time.zone.parse('2026-11-01'))
    field = stub(visible_by?: true)
    IssueCustomField.stubs(:find_by).with(id: 57).returns(field)
    previous = User.current
    User.current = @actor
    @controller.instance_variable_set(:@award_project_ids, [@project.id])
    @controller.instance_variable_set(:@award_scope_differences, {})
    @controller.instance_variable_set(:@period_end, Date.new(2026, 11, 30))
    # Simulate the visibility relation returned by the host; the scoped SQL
    # comparison must not depend on role. No hidden issue IDs are returned.
    Issue.stubs(:visible).with(@actor).returns(Issue.all)
    assert @controller.send(:v10ha_quality_scope_complete?)
    @controller.remove_instance_variable(:@award_project_coverage)
    Issue.stubs(:visible).with(@actor).returns(Issue.where.not(id: issue.id))
    assert_not @controller.send(:v10ha_quality_scope_complete?)
    diagnostics = @controller.instance_variable_get(:@award_coverage_diagnostics)
    assert_equal [{ project_id: @project.id, name: @project.name, reasons: ['Complete issue visibility not verified'] }], diagnostics
    @controller.remove_instance_variable(:@award_project_coverage)
    issue.update_columns(created_on: Time.zone.parse('2026-12-01'))
    assert @controller.send(:v10ha_quality_scope_complete?), 'hidden issue created after RED is outside scope'
  ensure
    User.current = previous if previous
  end

  test 'V10HA verifies exact owner-period Efficiency time coverage without returning hidden data' do
    entry = TimeEntry.where.not(issue_id: nil).first!
    previous = User.current
    User.current = @actor
    @controller.instance_variable_set(:@periodic_time_available, true)
    @controller.instance_variable_set(:@award_scope_differences, {})
    @controller.instance_variable_set(:@award_coverage_diagnostics, [])
    @controller.instance_variable_set(:@period_start, entry.spent_on.beginning_of_month)
    @controller.instance_variable_set(:@period_end, entry.spent_on.end_of_month)
    time = { metrics: { 'efficiency' => { rows: [{ id: entry.issue_id }] } } }
    TimeEntry.stubs(:visible).with(@actor).returns(TimeEntry.all)
    assert_equal 'Verified', @controller.send(:v10ha_efficiency_coverage, time, entry.user_id.to_s)[:status]
    # Another user's, unrelated ticket's or outside-month entry is not part of
    # this developer's actual paired owner-hour denominator.
    TimeEntry.stubs(:visible).with(@actor).returns(TimeEntry.where.not(id: entry.id))
    result = @controller.send(:v10ha_efficiency_coverage, time, entry.user_id.to_s)
    assert_equal 'Incomplete', result[:status]
    assert_equal [:reason, :status], result.keys.sort
    assert_equal 'Verified', @controller.send(:v10ha_efficiency_coverage, time, (entry.user_id + 100000).to_s)[:status]
    unrelated = { metrics: { 'efficiency' => { rows: [{ id: entry.issue_id + 100000 }] } } }
    assert_equal 'Verified', @controller.send(:v10ha_efficiency_coverage, unrelated, entry.user_id.to_s)[:status]
    @controller.instance_variable_set(:@period_start, entry.spent_on.next_month.beginning_of_month)
    @controller.instance_variable_set(:@period_end, entry.spent_on.next_month.end_of_month)
    assert_equal 'Verified', @controller.send(:v10ha_efficiency_coverage, time, entry.user_id.to_s)[:status]
    @controller.instance_variable_set(:@periodic_time_available, false)
    assert_equal 'Incomplete', @controller.send(:v10ha_efficiency_coverage, time, entry.user_id.to_s)[:status]
  ensure
    User.current = previous if previous
  end

  test 'award needs no separate child grant when all source levels match' do
    child = Project.create!(name: 'Shared source child', identifier: 'shared-source-award-child', parent: @project)
    child.enabled_module_names |= ['ticket_journey']
    Member.create!(project: child, principal: @actor, roles: [@role])
    reviewer = Role.create!(name: 'Parent award reviewer', permissions: @role.permissions | [:view_developer_of_the_month])
    member = Member.find_by!(project: @project, user: @actor)
    member.role_ids = [reviewer.id]
    member.save!
    get :developer_award, params: { project_id: @project.identifier }
    assert_response :success
    assert_includes @controller.instance_variable_get(:@award_project_ids), child.id
    @controller.instance_variable_get(:@developer_award_source_ids).each_value do |ids|
      assert_includes ids, child.id
    end
    assert_empty @controller.instance_variable_get(:@award_scope_differences)
    assert_select '.developer-award-scope-warning', count: 0
  end

  test 'parent award permission includes dashboard-enabled children with matching source access only' do
    child = Project.create!(name: 'Award restricted child', identifier: 'award-restricted-child', parent: @project)
    child.enabled_module_names |= ['ticket_journey']
    Member.create!(project: child, principal: @actor, roles: [@role])
    disabled = Project.create!(name: 'Dashboard disabled child', identifier: 'dashboard-disabled-award-child', parent: @project)
    disabled.enabled_module_names -= ['ticket_journey']
    Member.create!(project: disabled, principal: @actor, roles: [@role])
    limited = Project.create!(name: 'Limited source child', identifier: 'limited-source-award-child', parent: @project)
    limited.enabled_module_names |= ['ticket_journey']
    limited_role = Role.create!(name: 'Tickets only reviewer', permissions: [:view_issues,
      :view_performance_tickets_level_1, :view_performance_tickets_level_2, :view_performance_tickets_level_3])
    Member.create!(project: limited, principal: @actor, roles: [limited_role])
    reviewer = Role.create!(name: 'Confidential award review', permissions: @role.permissions | [:view_developer_of_the_month])
    member = Member.find_by!(project: @project, user: @actor)
    member.role_ids = [reviewer.id]
    member.save!
    get :developer_award, params: { project_id: @project.identifier }
    assert_response :success
    projects = @controller.instance_variable_get(:@developer_award_project_access_ids)
    assert_includes projects, @project.id
    assert_includes projects, child.id
    assert_not_includes projects, disabled.id
    assert_not_includes projects, limited.id
    differences = @controller.instance_variable_get(:@award_scope_differences)
    assert_includes differences.fetch('tickets').fetch(:source_only), limited.id
    assert_not_includes differences.fetch('tickets').fetch(:source_only), child.id
    assert_not_includes differences.fetch('tickets').fetch(:source_only), disabled.id
    assert_select '.developer-award-scope-warning', text: /Project scope mismatch/
    # The parent grant authorizes this parent report, not a new direct award
    # report on a child whose role has ordinary Performance access only.
    get :developer_award, params: { project_id: child.identifier }
    assert_response :forbidden
    get :developer_award, params: { project_id: child.identifier, owner_ids: [@actor.id], format: 'csv' }
    assert_response :forbidden
  end
end
