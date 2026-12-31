class CreateTicketJourneyAwardBaselines < ActiveRecord::Migration[7.2]
  def change
    create_table :ticket_journey_award_baselines do |table|
      table.bigint :project_id, null: false
      table.date :month, null: false
      table.bigint :owner_id, null: false
      table.bigint :user_id, null: false
      table.string :policy, null: false
      table.string :scope_digest, null: false, limit: 64
      table.text :scope, null: false
      table.decimal :expected_cw, precision: 20, scale: 6, null: false
      table.date :effective_on, null: false
      table.text :source, null: false
      table.text :reason, null: false
      table.bigint :supersedes_id
      table.datetime :created_at, null: false
      table.index [:project_id, :month, :owner_id, :policy, :scope_digest, :id], name: 'idx_tj_award_baseline_scope'
    end
  end
end
