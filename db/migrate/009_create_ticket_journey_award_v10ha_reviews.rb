class CreateTicketJourneyAwardV10haReviews < ActiveRecord::Migration[7.2]
  def change
    create_table :ticket_journey_award_v10ha_reviews do |table|
      table.bigint :project_id, null: false
      table.date :month, null: false
      table.bigint :owner_id, null: false
      table.bigint :issue_id, null: false
      table.bigint :user_id, null: false
      table.string :scope_digest, null: false, limit: 64
      table.string :evidence_digest, null: false, limit: 64
      table.string :criterion, null: false
      table.string :decision, null: false
      table.text :reason, null: false
      table.bigint :supersedes_id
      table.datetime :created_at, null: false
      table.index [:project_id, :month, :scope_digest, :owner_id, :issue_id, :id], name: 'idx_tj_v10ha_review_scope'
    end
  end
end
