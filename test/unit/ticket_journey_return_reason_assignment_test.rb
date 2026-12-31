require File.expand_path('../test_helper', __dir__)

class TicketJourneyReturnReasonAssignmentTest < ActiveSupport::TestCase
  fixtures :all

  setup do
    @issue = Issue.find(1)
    @user = User.find(1)
    @previous_user = User.current
    User.current = @user
    @issue.tracker.update!(name: 'Bug')
    @returned = IssueStatus.find_by(name: 'Returned') || IssueStatus.create!(name: 'Returned', is_closed: false)
    @source = IssueStatus.where.not(id: @returned.id).first
    @source.update!(name: 'Review', is_closed: false)
    @field = IssueCustomField.create!(id: TicketJourneyController::RETURN_REASON_CF_ID, name: 'Return Reason', field_format: 'list',
      possible_values: ['Caused Side Effect', 'False QA Pass'], is_for_all: true, tracker_ids: [@issue.tracker_id])
    CustomValue.create!(customized: @issue, custom_field: @field, value: 'False QA Pass')
    @issue.reload
    @journal = Journal.create!(journalized: @issue, user: @user, notes: 'Historical return')
    @detail = @journal.details.create!(property: 'attr', prop_key: 'status_id', old_value: @source.id.to_s, value: @returned.id.to_s)
  end

  teardown do
    User.current = @previous_user
  end

  test 'assignment and revision append evidence without changing original journal or issue' do
    before = @issue.reload.attributes
    count = @issue.tj_return_count
    details = @journal.details.reload.map(&:attributes)
    assert_difference 'TicketJourneyReturnReasonAssignment.count', 2 do
      assert_nil assign('Caused Side Effect')
      assert_nil assign('False QA Pass')
      assert assign('False QA Pass').present?
    end
    assert_equal before, @issue.reload.attributes
    assert_equal 'False QA Pass', @issue.custom_field_value(@field.id)
    assert_equal count, @issue.tj_return_count
    assert_equal details, @journal.details.reload.map(&:attributes)
    records = TicketJourneyReturnReasonAssignment.where(issue_id: @issue.id, journal_detail_id: @detail.id).order(:id)
    assert_equal ['Caused Side Effect', 'False QA Pass'], records.pluck(:return_reason)
    history = TicketJourneyPerformance.history_for([@issue.id], Date.current, include_return_reason: true, user: @user)
    event = TicketJourneyQaReport.changes(history.fetch(@issue.id), IssueStatus.all.index_by { |status| status.id.to_s }).find { |change| change[:id] == @detail.id }
    assert_equal 'False QA Pass', event[:reason]
    assert_nil event[:recorded_reason]
    assert_equal records.map(&:id), event[:reason_assignment_history].map(&:id)
  end

  test 'invalid reason, absent explanation and original recorded reason are rejected' do
    assert_no_difference 'TicketJourneyReturnReasonAssignment.count' do
      assert assign('Invented reason').present?
      assert assign('Caused Side Effect', explanation: ' ').present?
      @journal.details.create!(property: 'cf', prop_key: '66', value: 'Caused Side Effect')
      assert assign('False QA Pass').present?
    end
  end

  test 'another issue cannot assign an incident and private journal assignments are not loaded for unauthorized viewers' do
    other = Issue.where.not(id: @issue.id).first
    assert_no_difference 'TicketJourneyReturnReasonAssignment.count' do
      assert TicketJourneyReturnReasonAssignment.assign(other, detail_id: @detail.id, reason: 'Caused Side Effect', explanation: 'Confirmed', user: @user).present?
    end
    @journal.update!(private_notes: true)
    assert_nil assign('Caused Side Effect')
    viewer = User.where.not(id: @user.id).where(admin: false).first
    viewer.stubs(:allowed_to?).with(:view_private_notes, anything).returns(false)
    history = TicketJourneyPerformance.history_for([@issue.id], Date.current, include_return_reason: true, user: viewer)
    entry = history.fetch(@issue.id).find { |journal| journal.id == @journal.id }
    assert_nil entry.return_reason_assignments
  end

  private

  def assign(reason, explanation: 'Confirmed with the original returner')
    TicketJourneyReturnReasonAssignment.assign(@issue, detail_id: @detail.id, reason: reason, explanation: explanation, user: @user)
  end
end
