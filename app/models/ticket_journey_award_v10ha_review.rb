class TicketJourneyAwardV10haReview < ActiveRecord::Base
  validates :project_id, :month, :owner_id, :issue_id, :user_id, presence: true
  validates :criterion, inclusion: { in: ['quality'] }
  validates :decision, inclusion: { in: %w[accept reopen] }
  validates :scope_digest, :evidence_digest, format: { with: /\A[0-9a-f]{64}\z/ }
  validates :reason, presence: true, length: { maximum: 1000 }
  validate :completed_period
  before_update { throw :abort }
  before_destroy { throw :abort }

  private

  def completed_period
    errors.add(:month, 'must be the first day of a completed month') if month && (month.day != 1 || month.end_of_month >= Date.current)
  end
end
