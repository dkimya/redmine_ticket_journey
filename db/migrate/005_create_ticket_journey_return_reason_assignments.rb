class CreateTicketJourneyReturnReasonAssignments < ActiveRecord::Migration[7.2]
  def change
    create_table :ticket_journey_return_reason_assignments do |table|
      table.bigint :issue_id, null: false
      table.bigint :journal_detail_id, null: false
      table.bigint :user_id, null: false
      table.string :return_reason, null: false
      table.text :explanation, null: false
      table.datetime :created_at, null: false
      table.index [:issue_id, :journal_detail_id, :id], name: 'idx_tj_return_reason_issue_event'
    end
  end
end
