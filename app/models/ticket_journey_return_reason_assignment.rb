# An append-only annotation of an existing status transition, not a ticket edit.
class TicketJourneyReturnReasonAssignment < ActiveRecord::Base
  validates :issue_id, :journal_detail_id, :user_id, presence: true
  validates :return_reason, presence: true, length: { maximum: 255 }
  validates :explanation, presence: true, length: { maximum: 1000 }

  def self.field_for(issue)
    field = issue.visible_custom_field_values.find do |value|
      TicketJourney::ReturnReasonWorkflow.return_reason_field?(value.custom_field)
    end&.custom_field
    field if field && field.field_format == 'list' && !field.multiple?
  end

  def self.journal_visible?(journal, user, project)
    !journal.private_notes? || journal.user_id == user.id || user.allowed_to?(:view_private_notes, project)
  end

  def self.recorded_reason(journal)
    journal.details.reverse.find do |detail|
      detail.property == 'cf' && detail.prop_key == TicketJourneyController::RETURN_REASON_CF_ID.to_s
    end&.value.to_s.strip.presence
  end

  def self.assignment_for(journal, detail)
    assignments_for(journal, detail).last
  end

  def self.assignments_for(journal, detail)
    return [] unless journal.respond_to?(:return_reason_assignments) && journal.return_reason_assignments&.key?(detail.id)
    return [] if recorded_reason(journal)

    journal.return_reason_assignments&.fetch(detail.id, []) || []
  end

  # Enrich the existing batched scalar histories; never synthesize CF details.
  # Only assignments on journals visible to this viewer are loaded.
  def self.attach(history, user: User.current)
    return history if history.empty?

    records = where(issue_id: history.keys).order(:id).group_by(&:issue_id)
    return history if records.empty?

    issues = Issue.where(id: records.keys).includes(:project).index_by(&:id)
    entry_ids = records.flat_map do |issue_id, assignments|
      detail_ids = assignments.map(&:journal_detail_id).to_set
      history.fetch(issue_id, []).filter_map { |journal| journal.id if journal.details.any? { |detail| detail_ids.include?(detail.id) } }
    end
    visible_ids = Journal.where(id: entry_ids, journalized_type: 'Issue').select(:id, :journalized_id, :user_id, :private_notes).filter_map do |journal|
      issue = issues[journal.journalized_id]
      journal.id if issue && journal_visible?(journal, user, issue.project)
    end.to_set
    records.each do |issue_id, assignments|
      by_detail = assignments.group_by(&:journal_detail_id)
      history.fetch(issue_id, []).each do |journal|
        next unless visible_ids.include?(journal.id)

        journal.return_reason_assignments = by_detail.slice(*journal.details.map(&:id))
      end
    end
    history
  end

  def self.incidents(issue, user: User.current)
    history = TicketJourneyPerformance.history_for([issue.id], Date.current, include_return_reason: true, user: user)
    visible_ids = Journal.where(journalized_type: 'Issue', journalized_id: issue.id, id: history.fetch(issue.id, []).map(&:id)).select(:id, :user_id, :private_notes).filter_map do |journal|
      journal.id if journal_visible?(journal, user, issue.project)
    end.to_set
    statuses = IssueStatus.all.index_by { |status| status.id.to_s }
    TicketJourneyQaReport.changes(history.fetch(issue.id, []).select { |journal| visible_ids.include?(journal.id) }, statuses)
      .select { |event| event[:to] == 'Returned' && event[:from] != event[:to] }
  end

  # Controllers must first check dashboard scope and the separate management permission.
  def self.assign(issue, detail_id:, reason:, explanation:, user: User.current)
    return 'Return incident is unavailable.' unless detail_id.to_s.match?(/\A[1-9]\d*\z/)

    issue.with_lock do
      field = field_for(issue)
      return 'Return Reason is unavailable or invalid.' unless field && field.possible_values.include?(reason)

      detail = JournalDetail.joins(:journal).where(journals: { journalized_type: 'Issue', journalized_id: issue.id },
        property: 'attr', prop_key: 'status_id').find_by(id: detail_id)
      return 'Return incident is unavailable.' unless detail && detail.old_value != detail.value &&
        IssueStatus.find_by(id: detail.value)&.name == 'Returned' && journal_visible?(detail.journal, user, issue.project)
      return 'This incident already has an original recorded reason.' if recorded_reason(detail.journal)

      records = where(issue_id: issue.id, journal_detail_id: detail.id)
      return 'This reason is already assigned.' if records.order(:id).last&.return_reason == reason

      record = records.build(user_id: user.id, return_reason: reason, explanation: explanation.to_s.strip)
      return record.errors.full_messages.to_sentence unless record.save
    end
    nil
  end
end
