require File.expand_path('../test_helper', __dir__)

class TicketJourneyReturnHistoryTest < ActionController::TestCase
  tests TicketJourneyController
  fixtures :all

  setup do
    @request.session[:user_id] = 1
    @issue = Issue.find(1)
    @project = @issue.project
    @project.enabled_module_names |= ['ticket_journey']
    @issue.tracker.update!(name: 'Bug')
    returned = IssueStatus.create!(name: 'Returned', is_closed: false)
    review = IssueStatus.find(1)
    review.update!(name: 'Review')
    field = IssueCustomField.create!(id: TicketJourneyController::RETURN_REASON_CF_ID, name: 'Return Reason', field_format: 'list',
      possible_values: ['Caused Side Effect', 'False QA Pass'], is_for_all: true, tracker_ids: [@issue.tracker_id])
    CustomValue.create!(customized: @issue, custom_field: field, value: 'False QA Pass')
    journal = Journal.create!(journalized: @issue, user: User.find(2), notes: 'Return without a reason')
    @detail = journal.details.create!(property: 'attr', prop_key: 'status_id', old_value: review.id.to_s, value: returned.id.to_s)
  end

  test 'PMO ticket details display assigned incident reason and audit alongside the original history link' do
    get :index, params: { project_id: @project.identifier, issue_id: @issue.id, view: 'detail' }
    assert_response :success
    assert_select '#return-history', count: 1
    assert_select '#return-history summary', text: 'Assign Return Reason', minimum: 1
    assert_difference 'TicketJourneyReturnReasonAssignment.count', 1 do
      post :return_reason_assignment, params: { project_id: @project.identifier, issue_id: @issue.id, journal_detail_id: @detail.id,
        return_reason: 'Caused Side Effect', explanation: 'Confirmed by original returner' }
      assert_response :see_other
    end
    get :index, params: { project_id: @project.identifier, issue_id: @issue.id, view: 'detail' }
    assert_response :success
    assert_select '#return-history summary', text: 'Revise assigned reason', count: 1
    assert_select '#return-history li', text: /Confirmed by original returner/
  end
end
