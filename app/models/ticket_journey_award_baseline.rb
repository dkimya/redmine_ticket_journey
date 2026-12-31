class TicketJourneyAwardBaseline < ActiveRecord::Base
  validates :project_id, :month, :owner_id, :user_id, :effective_on, :scope, presence: true
  validates :policy, inclusion: { in: ['V10HA'] }
  validates :scope_digest, format: { with: /\A[0-9a-f]{64}\z/ }
  validates :expected_cw, numericality: { greater_than: 0, less_than: 100_000_000_000_000 }
  validates :source, :reason, presence: true, length: { maximum: 1000 }
  validate :valid_period

  # Append-only even when called outside the controller. Revisions reference the
  # prior record; the previous expected CW is never replaced in place.
  before_update { throw :abort }
  before_destroy { throw :abort }

  def self.scoped(project_id, month, scope_digest)
    where(project_id: project_id, month: month, policy: 'V10HA', scope_digest: scope_digest)
  end

  private

  def valid_period
    return unless month
    errors.add(:month, 'must be the first day of a completed month') if month.day != 1 || month.end_of_month >= Date.current
    errors.add(:effective_on, 'must be effective by report end') if effective_on && effective_on > month.end_of_month
  end
end
