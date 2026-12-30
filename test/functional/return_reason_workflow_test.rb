require File.expand_path('../test_helper', __dir__)

class ReturnReasonWorkflowTest < ActionController::TestCase
  tests IssuesController
  fixtures :all

  setup do
    @actor = User.find(1)
    @request.session[:user_id] = @actor.id
    @issue = Issue.find(1)
    @issue.tracker.update!(name: 'Bug')
    @review = IssueStatus.find(1)
    @review.update!(name: 'Review', is_closed: false)
    @returned = IssueStatus.create!(name: 'Returned', is_closed: false)
    role = Role.find(1)
    [[@review, @returned], [@returned, @review]].each do |from, to|
      WorkflowTransition.create!(tracker_id: @issue.tracker_id, role_id: role.id,
        old_status_id: from.id, new_status_id: to.id)
    end
    @issue.update_column(:status_id, @review.id)
    @field = IssueCustomField.create!(id: TicketJourneyController::RETURN_REASON_CF_ID,
      name: 'Return Reason', field_format: 'list', possible_values: ['False QA Pass', 'Wrong Implementation'],
      is_for_all: true, tracker_ids: [@issue.tracker_id])
    CustomValue.create!(customized: @issue, custom_field: @field, value: 'False QA Pass')
    @issue.reload
  end

  test 'HTML edit requires a fresh confirmation and preserves the old reason on rejection' do
    get :edit, params: { id: @issue.id }
    assert_response :success
    assert_select 'input[name=ticket_journey_return_reason_confirmed][data-tj-return-reason]', count: 1
    assert_no_difference 'Journal.count' do
      put :update, params: { id: @issue.id, issue: { status_id: @returned.id,
        custom_field_values: { @field.id.to_s => 'False QA Pass' } } }
      assert_response :success
    end
    assert_equal @review.id, @issue.reload.status_id
    assert_equal 'False QA Pass', @issue.custom_field_value(@field.id)
  end

  test 'HTML confirmed repeated reason is recorded in the same status journal once' do
    count = @issue.tj_return_count
    put :update, params: { id: @issue.id, ticket_journey_return_reason_confirmed: 'False QA Pass',
      issue: { status_id: @returned.id, custom_field_values: { @field.id.to_s => 'False QA Pass' } } }
    assert_response :redirect
    assert_equal @returned.id, @issue.reload.status_id
    assert_equal count + 1, @issue.tj_return_count
    assert_return_journal('False QA Pass', 'False QA Pass')
  end

  test 'private notes do not separate the return status from its reason' do
    put :update, params: { id: @issue.id, ticket_journey_return_reason_confirmed: 'False QA Pass',
      issue: { status_id: @returned.id, custom_field_values: { @field.id.to_s => 'False QA Pass' },
        notes: 'Private follow-up', private_notes: '1' } }
    assert_response :redirect
    assert_equal @returned.id, @issue.reload.status_id
    status_journal = @issue.journals.order(:id).reverse.find do |entry|
      entry.details.any? { |detail| detail.property == 'attr' && detail.prop_key == 'status_id' && detail.value == @returned.id.to_s }
    end
    assert_not_nil status_journal
    assert_equal 'False QA Pass', status_journal.details.select { |detail| detail.property == 'cf' && detail.prop_key == @field.id.to_s }.sole.value
    assert_not status_journal.private_notes?
  end

  test 'API rejects omitted reason and accepts an explicitly supplied changed reason' do
    Setting.rest_api_enabled = '1'
    @request.headers['X-Redmine-API-Key'] = @actor.api_key
    put :update, params: { id: @issue.id, format: 'json', issue: { status_id: @returned.id } }
    assert_response 422
    assert_equal @review.id, @issue.reload.status_id
    put :update, params: { id: @issue.id, format: 'json', issue: { status_id: @returned.id,
      custom_field_values: { @field.id.to_s => '' } } }
    assert_response 422
    assert_equal 'False QA Pass', @issue.reload.custom_field_value(@field.id)
    put :update, params: { id: @issue.id, format: 'json', issue: { status_id: @returned.id,
      custom_fields: [{ id: @field.id, value: 'Wrong Implementation' }] } }
    assert_response :no_content
    assert_equal @returned.id, @issue.reload.status_id
    assert_return_journal('False QA Pass', 'Wrong Implementation')
  end

  test 'bulk return cannot reuse implicit reason but can explicitly select it' do
    post :bulk_update, params: { ids: [@issue.id], issue: { status_id: @returned.id } }
    assert_response :success
    assert_equal @review.id, @issue.reload.status_id
    post :bulk_update, params: { ids: [@issue.id], issue: { status_id: @returned.id,
      custom_field_values: { @field.id.to_s => 'False QA Pass' } } }
    assert_response :redirect
    assert_equal @returned.id, @issue.reload.status_id
    assert_return_journal('False QA Pass', 'False QA Pass')
  end

  test 'ordinary edits and leaving Returned do not require a new reason' do
    @issue.update_column(:status_id, @returned.id)
    put :update, params: { id: @issue.id, issue: { subject: 'Ordinary update' } }
    assert_response :redirect
    assert_equal @returned.id, @issue.reload.status_id
    put :update, params: { id: @issue.id, issue: { status_id: @review.id } }
    assert_response :redirect
    assert_equal @review.id, @issue.reload.status_id
    assert_equal 'False QA Pass', @issue.custom_field_value(@field.id)
  end

  test 'direct status save cannot bypass a newly selected reason or journal' do
    @issue.status_id = @returned.id
    assert_not @issue.save
    assert_includes @issue.errors.full_messages, 'Select a Return Reason for this return before saving.'
    assert_equal @review.id, @issue.reload.status_id
  end

  private

  def assert_return_journal(old_reason, new_reason)
    journal = @issue.journals.order(:id).last
    details = journal.details.to_a
    status = details.select { |detail| detail.property == 'attr' && detail.prop_key == 'status_id' }.sole
    reason = details.select { |detail| detail.property == 'cf' && detail.prop_key == @field.id.to_s }.sole
    assert_equal [@review.id.to_s, @returned.id.to_s], [status.old_value, status.value]
    assert_equal [old_reason, new_reason], [reason.old_value, reason.value]
    statuses = IssueStatus.all.index_by { |entry| entry.id.to_s }
    assert_equal new_reason, TicketJourneyQaReport.changes([journal], statuses).sole[:reason]
    assert_equal new_reason, @issue.custom_field_value(@field.id)
  end
end
