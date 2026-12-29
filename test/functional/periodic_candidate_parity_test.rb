require File.expand_path('../test_helper', __dir__)

class PeriodicCandidateParityTest < ActionController::TestCase
  tests PerformanceDashboardController
  fixtures :all

  setup do
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enabled_module_names |= ['ticket_journey']
    @first, @last = Date.new(2020, 1, 1), Date.new(2020, 1, 31)
    @issues = [Issue.find(1), Issue.find(2), Issue.find(3)]
    tracker = @issues.first.tracker
    tracker.update!(name: 'Bug')
    @issues.each do |issue|
      issue.update_columns(project_id: @project.id, tracker_id: tracker.id,
        created_on: (@first - 5).in_time_zone, due_date: @first + 5, estimated_hours: 10)
    end
    Issue.stubs(:visible).returns(Issue.where(id: @issues.map(&:id)))
    [User.find(1), User.find(2)].each do |user|
      user.update_column(:status, Principal::STATUS_ACTIVE)
      Member.create!(project: @project, principal: user, roles: [Role.find(1)]) unless Member.exists?(project_id: @project.id, user_id: user.id)
    end
    { 57 => ['user', %w[1 2] + ['']], 70 => ['float', %w[5 8 3]] }.each do |id, (format, values)|
      field = IssueCustomField.find_by(id: id) || IssueCustomField.create!(id: id, name: "Parity field #{id}",
        field_format: format, is_for_all: true, tracker_ids: Tracker.pluck(:id))
      CustomValue.where(customized_type: 'Issue', customized_id: @issues.map(&:id), custom_field_id: id).delete_all
      @issues.zip(values).each { |issue, value| CustomValue.create!(customized: issue, custom_field: field, value: value) }
    end
    todo, done = IssueStatus.find(1), IssueStatus.find(2)
    todo.update!(name: 'To-Do', is_closed: false)
    done.update!(name: 'Done / Closed', is_closed: true)
    Journal.where(journalized_type: 'Issue', journalized_id: @issues.map(&:id)).destroy_all
    @issues.each { |issue| issue.update_column(:status_id, todo.id) }
    @issues.first.update_column(:status_id, done.id)
    journal = Journal.create!(journalized: @issues.first, user: User.find(1), created_on: (@first + 2).in_time_zone)
    journal.details.create!(property: 'attr', prop_key: 'status_id', old_value: todo.id.to_s, value: done.id.to_s)
    TimeEntry.where(issue_id: @issues.map(&:id)).delete_all
    [[@issues.first, 2], [@issues.last, 3]].each do |issue, hours|
      TimeEntry.create!(project: @project, issue: issue, activity: @project.activities.first,
        spent_on: @first + 1, hours: hours, user: User.find(1), author: User.find(1))
    end
  end

  test 'candidate path defaults on and retains a rollback switch and plugin fallback' do
    previous = ENV['REDMINE_PERIODIC_CANDIDATE_FILTER']
    ENV.delete('REDMINE_PERIODIC_CANDIDATE_FILTER')
    TicketJourneyPerformance.stubs(:native_issue_field_reader?).returns(true)
    assert @controller.send(:periodic_candidate_filter_enabled?)
    ENV['REDMINE_PERIODIC_CANDIDATE_FILTER'] = '0'
    refute @controller.send(:periodic_candidate_filter_enabled?)
    ENV.delete('REDMINE_PERIODIC_CANDIDATE_FILTER')
    TicketJourneyPerformance.stubs(:native_issue_field_reader?).returns(false)
    refute @controller.send(:periodic_candidate_filter_enabled?)
  ensure
    ENV['REDMINE_PERIODIC_CANDIDATE_FILTER'] = previous
  end

  test 'award delivery matches single-owner Periodic Tickets in the same project scope' do
    Project.where('lft >= ? AND rgt <= ?', @project.lft, @project.rgt).each do |project|
      project.enabled_module_names |= ['ticket_journey']
    end
    params = { project_id: @project.identifier, dashboard_type: 'periodic', tab: 'tickets',
      rsd: @first.iso8601, red: @last.iso8601, owner_ids: ['1'] }
    get :index, params: params
    assert_response :success
    source = @controller.instance_variable_get(:@periodic_report)
    assert_includes source[:sets]['completed'].pluck(:id), @issues.first.id

    get :developer_award, params: { project_id: @project.identifier, month: '2020-01', owner_ids: %w[1 2] }
    assert_response :success
    assert_empty @controller.instance_variable_get(:@award_scope_differences)
    entry = @controller.instance_variable_get(:@award_entries).find { |row| row[:owner].id == 1 }
    assert_equal source[:summaries]['expected'], entry[:expected]
    assert_equal source[:summaries]['completed'], entry[:completed]
    assert_equal source[:sets]['expected'].pluck(:id).sort, entry[:evidence]['delivery'].pluck(:id).sort
    assert_equal source[:sets]['completed'].pluck(:id).sort, entry[:completed_ids].sort
    assert_equal 'Pass', entry[:criteria]['delivery'][:check]
  end

  %w[tickets returns time].each do |tab|
    test "#{tab} report and contributors agree between full and candidate scans" do
      params = { project_id: @project.identifier, dashboard_type: 'periodic', tab: tab,
        rsd: @first.iso8601, red: @last.iso8601 }
      report_variable = { 'tickets' => :@periodic_report, 'returns' => :@periodic_return_report,
        'time' => :@periodic_time_report }.fetch(tab)
      owner_variable = { 'tickets' => :@periodic_owners, 'returns' => :@periodic_return_owners,
        'time' => :@periodic_time_owners }.fetch(tab)
      [%w[1], %w[1 2]].each do |owner_ids|
        results = [false, true].map do |enabled|
          @controller.stubs(:periodic_candidate_filter_enabled?).returns(enabled)
          get :index, params: params.merge(owner_ids: owner_ids)
          assert_response :success
          report = @controller.instance_variable_get(report_variable)
          assert report.present?
          if tab == 'time'
            assert_equal 5.0, @controller.instance_variable_get(:@time_mix)[:personal_summary][:total]
          else
            expected = @issues.first(owner_ids.size).map(&:id).sort
            assert_equal expected, @controller.instance_variable_get(:@periodic_report)[:sets]['expected'].pluck(:id).sort
          end
          # Compare all report values and contributor sets, plus individual
          # owner calculations, Time's auxiliary inputs and the owner picker.
          individual = Array(@controller.instance_variable_get(owner_variable)).map do |entry|
            [entry[:owner].id, entry[:report].deep_dup]
          end
          auxiliary = %i[@monthly_efficiency @work_rework @work_rework_months @time_mix].map do |name|
            @controller.instance_variable_get(name).deep_dup
          end
          [report.deep_dup, @controller.instance_variable_get(:@owners).map(&:id), individual, auxiliary]
        end
        assert_equal results.first, results.last
      end
    end
  end
end
