require File.expand_path('../test_helper', __dir__)

class PerformanceQaTest < ActionController::TestCase
  tests PerformanceDashboardController
  fixtures :all

  setup do
    @request.session[:user_id] = 1
    @issue = Issue.find(1)
    @project = @issue.project
    @project.enabled_module_names |= ['ticket_journey']
    @issue.tracker.update!(name: 'Bug')
    @params = { project_id: @project.identifier, issue_id: @issue.id, journal_detail_id: 101,
                as_of: Date.current.iso8601, decision: 'exclude', reason: 'Reviewed and found invalid' }
  end

  test 'QA navigation stays scan free until Apply' do
    TicketJourneyQaReport.expects(:new).never
    get :index, params: { project_id: @project.identifier, tab: 'qa' }
    assert_response :success
    assert_select '.performance-tabs a[aria-current="page"]', text: 'QA / Testers'
  end

  test 'QA summaries link to new-tab drill-downs and keep details collapsed' do
    get :index, params: { project_id: @project.identifier, tab: 'qa', calculate: '1' }
    assert_response :success
    assert_select 'h3', text: 'Test Workflow'
    assert_select 'a[href*="qa_detail=tickets"][target="_blank"]', minimum: 1
    assert_select '#qa-queue[open], #qa-tested[open], #qa-returns[open]', count: 0

    get :index, params: { project_id: @project.identifier, tab: 'qa', calculate: '1', qa_detail: 'tickets' }
    assert_response :success
    assert_template :qa_detail
  end

  test 'Ad-Hoc QA applies the issue filter to its report and preserves return navigation' do
    get :index, params: { project_id: @project.identifier, tab: 'qa', ad_hoc: '1',
      rsd: '', red: Date.current.iso8601, calculate: '1', owner_id: '1',
      f: ['subject'], op: { subject: '~' }, v: { subject: ['zz-ad-hoc-no-such-subject'] } }
    assert_response :success
    assert_empty @controller.instance_variable_get(:@qa_report).dashboard_rows
    assert_select '#query_form #filters-table'
    assert_select '#query_form input[name=owner_id][value="1"]'
    assert_select '#query_form input[name=red][required]'
    assert_select '.performance-tabs a', text: 'Tickets' do |links|
      query = Rack::Utils.parse_nested_query(URI.parse(links.first['href']).query)
      assert_equal '1', query['owner_id']
      assert_equal '', query['rsd']
      assert_equal ['zz-ad-hoc-no-such-subject'], query.dig('v', 'subject')
    end
  end

  test 'Periodic QA shows completion trends without a Live queue and validates interval links' do
    period = { project_id: @project.identifier, tab: 'qa', calculate: '1', dashboard_type: 'periodic',
      rsd: '2026-01-01', red: '2026-01-31' }
    get :index, params: period
    assert_response :success
    assert_select 'h3', text: 'Periodic QA Trends'
    assert_select 'svg[aria-labelledby^="qa-trend-"]', count: 3
    assert_select '#qa-queue', count: 0

    get :index, params: period.merge(qa_detail: 'score', qa_bucket: '2026-02-01')
    assert_response :not_found
  end

  test 'exclusion and reinstatement keep both decisions and leave the journal untouched' do
    field_id = TicketJourneyController::RETURN_REASON_CF_ID
    Issue.any_instance.stubs(:visible_custom_field_values).returns([stub(custom_field: stub(id: field_id))])
    TicketJourneyPerformance.stubs(:history_for).returns({})
    TicketJourneyQaReport.stubs(:changes).returns([
      { id: 100, at: 2.days.ago, from: 'Feedback', to: 'Review', user_id: 2 },
      { id: 101, at: 1.day.ago, from: 'Final Check', to: 'Returned', reason: 'False QA Pass' }
    ])
    assert_no_difference 'Journal.count' do
      assert_difference 'TicketJourneyQaCorrection.count', 2 do
        post :qa_correction, params: @params
        assert_response :see_other
        post :qa_correction, params: @params.merge(decision: 'reinstate', reason: 'Second review')
        assert_response :see_other
      end
    end
    entries = TicketJourneyQaCorrection.where(issue_id: @issue.id, journal_detail_id: 101).order(:id)
    assert_equal [true, false], entries.pluck(:excluded)
    assert_equal [1, 1], entries.pluck(:user_id)
  end

  test 'a denied correction does not create an audit entry' do
    @controller.stubs(:qa_correction_allowed?).returns(false)
    assert_no_difference 'TicketJourneyQaCorrection.count' do
      post :qa_correction, params: @params
    end
    assert_response :forbidden
  end

  test 'historical assignment requires independent permission and an incident without original reason' do
    @controller.stubs(:qa_reason_assignment_allowed?).returns(false)
    TicketJourneyReturnReasonAssignment.expects(:assign).never
    post :qa_reason_assignment, params: @params.merge(return_reason: 'Caused Side Effect', explanation: 'Confirmed by returner')
    assert_response :forbidden
  end

  test 'authorized historical assignment preserves the QA report context' do
    TicketJourneyPerformance.stubs(:history_for).returns({})
    TicketJourneyQaReport.stubs(:changes).returns([
      { id: 100, at: 2.days.ago, from: 'Feedback', to: 'Review', user_id: 2 },
      { id: 101, at: 1.day.ago, from: 'Review', to: 'Returned', reason: nil, recorded_reason: nil }
    ])
    TicketJourneyReturnReasonAssignment.expects(:assign).with(@issue, detail_id: 101, reason: 'Caused Side Effect', explanation: 'Confirmed by returner').returns(nil)
    post :qa_reason_assignment, params: @params.merge(return_reason: 'Caused Side Effect', explanation: 'Confirmed by returner')
    assert_response :see_other
    assert_includes response.location, 'qa-return-101'
    assert_includes response.location, 'tab=qa'
  end

  test 'missing reasons alone do not render an empty Corrections column' do
    stub_return_review(reason: nil)
    get :index, params: { project_id: @project.identifier, tab: 'qa', calculate: '1' }
    assert_response :success
    assert_select '#qa-returns th', text: 'Corrections', count: 0
    assert_select '#qa-returns td', text: /No reason recorded on this return/
    assert_select '#qa-returns tbody tr td', count: 6
  end

  test 'correctable False QA Pass keeps the Corrections column and action' do
    stub_return_review(reason: 'False QA Pass')
    get :index, params: { project_id: @project.identifier, tab: 'qa', calculate: '1' }
    assert_response :success
    assert_select '#qa-returns th', text: 'Corrections', count: 1
    assert_select '#qa-returns summary', text: 'Exclude from QA scoring', count: 1
  end

  test 'a read-only viewer with no correction history sees no Corrections column' do
    stub_return_review(reason: 'False QA Pass')
    @controller.stubs(:qa_correction_allowed?).returns(false)
    get :index, params: { project_id: @project.identifier, tab: 'qa', calculate: '1' }
    assert_response :success
    assert_select '#qa-returns th', text: 'Corrections', count: 0
  end

  test 'visible correction history keeps the column even without write access' do
    record = TicketJourneyQaCorrection.create!(issue_id: @issue.id, journal_detail_id: 101,
      user_id: 1, reason: 'Reviewed', excluded: true)
    stub_return_review(reason: 'False QA Pass', audit: [record])
    @controller.stubs(:qa_correction_allowed?).returns(false)
    get :index, params: { project_id: @project.identifier, tab: 'qa', calculate: '1' }
    assert_response :success
    assert_select '#qa-returns th', text: 'Corrections', count: 1
    assert_select '#qa-returns summary', text: 'Correction history (1)', count: 1
    assert_select '#qa-returns form', count: 0
  end

  private

  def stub_return_review(reason:, audit: [])
    journal = Journal.create!(journalized: @issue, user: User.find(1), notes: 'QA review fixture')
    row = { issue: @issue, reason_visible: true, points: nil, audit: audit,
      event: { id: 101, journal_id: journal.id, at: journal.created_on, user_id: 1,
        from: 'Final Check', reason: reason,
        pass: { journal_id: journal.id, at: journal.created_on, user_id: 1 } } }
    TicketJourneyQaReport.any_instance.stubs(:returns).returns([row])
  end
end
