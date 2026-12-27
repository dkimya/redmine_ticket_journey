require File.expand_path('../test_helper', __dir__)

class LiveCandidateParityTest < ActionController::TestCase
  tests PerformanceDashboardController
  fixtures :all

  setup do
    @request.session[:user_id] = 1
    @project = Project.find(1)
    @project.enabled_module_names |= ['ticket_journey']
    @date = Date.new(2020, 1, 31)
    @issues = (1..4).map { |id| Issue.find(id) }
    tracker = @issues.first.tracker
    tracker.update!(name: 'Bug')
    open_status, done_status = IssueStatus.find(1), IssueStatus.find(2)
    open_status.update!(name: 'In Progress', is_closed: false)
    done_status.update!(name: 'Done / Closed', is_closed: true)
    @issues.each do |issue|
      issue.update_columns(project_id: @project.id, tracker_id: tracker.id, status_id: open_status.id,
        created_on: Date.new(2019, 6, 1).in_time_zone, start_date: Date.new(2019, 12, 1),
        due_date: @date - 5, estimated_hours: 10)
    end
    Issue.stubs(:visible).returns(Issue.where(id: @issues.map(&:id)))
    [User.find(1), User.find(2)].each do |user|
      user.update_column(:status, Principal::STATUS_ACTIVE)
      Member.create!(project: @project, principal: user, roles: [Role.find(1)]) unless Member.exists?(project_id: @project.id, user_id: user.id)
    end
    { 57 => ['user', ['1', '2', '', '2']], 70 => ['float', %w[5 8 3 2]] }.each do |id, (format, values)|
      field = IssueCustomField.find_by(id: id) || IssueCustomField.create!(id: id, name: "Live parity field #{id}",
        field_format: format, is_for_all: true, tracker_ids: Tracker.pluck(:id))
      CustomValue.where(customized_type: 'Issue', customized_id: @issues.map(&:id), custom_field_id: id).delete_all
      @issues.zip(values).each { |issue, value| CustomValue.create!(customized: issue, custom_field: field, value: value) }
    end
    Journal.where(journalized_type: 'Issue', journalized_id: @issues.map(&:id)).destroy_all
    # Issue 2 was reassigned during the five-month audit; issue 4 before it.
    [[@issues[1], Date.new(2019, 12, 10)], [@issues[3], Date.new(2019, 7, 10)]].each do |issue, date|
      journal = Journal.create!(journalized: issue, user: User.find(1), created_on: date.in_time_zone)
      journal.details.create!(property: 'cf', prop_key: '57', old_value: '1', value: '2')
    end
    @issues[1].update_column(:status_id, done_status.id)
    journal = Journal.create!(journalized: @issues[1], user: User.find(1), created_on: Date.new(2019, 12, 20).in_time_zone)
    journal.details.create!(property: 'attr', prop_key: 'status_id', old_value: open_status.id.to_s, value: done_status.id.to_s)
    TimeEntry.where(issue_id: @issues.map(&:id)).delete_all
    # The unowned third issue contributes to the independent booked-user
    # trend, not to ticket-owner-based current or monthly effort calculations.
    [[@issues[0], 2], [@issues[2], 3]].each do |issue, hours|
      TimeEntry.create!(project: @project, issue: issue, activity: @project.activities.first,
        spent_on: Date.new(2019, 12, 15), hours: hours, user: User.find(1), author: User.find(1))
    end
  end

  test 'live optimization defaults on but leaves fallback and Ad-Hoc intact' do
    previous = ENV['REDMINE_LIVE_CANDIDATE_FILTER']
    ENV.delete('REDMINE_LIVE_CANDIDATE_FILTER')
    TicketJourneyPerformance.stubs(:native_issue_field_reader?).returns(true)
    assert @controller.send(:live_candidate_filter_enabled?)
    ENV['REDMINE_LIVE_CANDIDATE_FILTER'] = '0'
    refute @controller.send(:live_candidate_filter_enabled?)
    ENV.delete('REDMINE_LIVE_CANDIDATE_FILTER')
    @controller.instance_variable_set(:@ad_hoc, true)
    refute @controller.send(:live_candidate_filter_enabled?)
    @controller.instance_variable_set(:@ad_hoc, false)
    TicketJourneyPerformance.stubs(:native_issue_field_reader?).returns(false)
    refute @controller.send(:live_candidate_filter_enabled?)
  ensure
    ENV['REDMINE_LIVE_CANDIDATE_FILTER'] = previous
  end

  %w[tickets returns time].each do |tab|
    test "#{tab} full and narrowed scans retain report values and audit/trend contributors" do
      report_var = { 'tickets' => :@report, 'returns' => :@returns, 'time' => :@time_report }.fetch(tab)
      comparison_var = { 'tickets' => :@comparison, 'returns' => :@return_comparison, 'time' => :@time_comparison }.fetch(tab)
      [%w[1], %w[1 2]].each do |owner_ids|
        results = [false, true].map do |enabled|
          @controller.stubs(:live_candidate_filter_enabled?).returns(enabled)
          get :index, params: { project_id: @project.identifier, tab: tab, as_of: @date.iso8601, owner_ids: owner_ids }
          assert_response :success
          report = @controller.instance_variable_get(report_var)
          assert report.present?
          assert_equal [@issues[1].id], @controller.instance_variable_get(:@owner_change_rows).pluck(:id)
          if tab == 'time'
            assert_equal 5.0, @controller.instance_variable_get(:@time_owner_trends).fetch('1').last[:logged_hours]
          end
          comparison = @controller.instance_variable_get(comparison_var).map { |entry| [entry[:owner].id, entry[:report].deep_dup] }
          auxiliary = %i[@owner_change_rows @delivery_trend @return_trend @time_trend @time_owner_trends
            @work_rework @work_rework_months @owner_time_report @leaderboard_points].map do |name|
            @controller.instance_variable_get(name).deep_dup
          end
          [report.deep_dup, comparison, auxiliary, @controller.instance_variable_get(:@owners).map(&:id)]
        end
        assert_equal results.first, results.last
      end
    end
  end

  test 'current open and historical owner change links match legacy contributors' do
    [false, true].each do |enabled|
      @controller.stubs(:live_candidate_filter_enabled?).returns(enabled)
      params = { project_id: @project.identifier, as_of: @date.iso8601, owner_id: '1' }
      get :index, params: params.merge(metric: 'open')
      assert_response :success
      assert_equal [@issues[0].id], @controller.instance_variable_get(:@matching_issue_ids)
      get :index, params: params.merge(metric: 'owner_changes')
      assert_response :success
      assert_equal [@issues[1].id], @controller.instance_variable_get(:@owner_change_rows).pluck(:id)
    end
  end
end
