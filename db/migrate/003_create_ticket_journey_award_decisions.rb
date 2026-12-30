class CreateTicketJourneyAwardDecisions < ActiveRecord::Migration[7.2]
  def change
    create_table :ticket_journey_award_decisions do |table|
      table.bigint :project_id, null: false
      table.date :month, null: false
      table.bigint :owner_id, null: false
      table.bigint :issue_id, null: false
      table.bigint :user_id, null: false
      table.string :criterion, null: false
      table.string :decision, null: false
      table.text :reason, null: false
      table.datetime :created_at, null: false
      table.index [:project_id, :month, :owner_id, :criterion, :issue_id, :id], name: 'idx_tj_award_decisions_scope'
    end
  end
end
