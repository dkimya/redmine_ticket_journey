class TicketJourneyAwardDecision < ActiveRecord::Base
  validates :project_id, :month, :owner_id, :issue_id, :user_id, presence: true
  validates :criterion, inclusion: { in: TicketJourney::DeveloperAward::CRITERIA.keys }
  validates :decision, inclusion: { in: %w[exclude accept reopen] }
  validates :reason, presence: true, length: { maximum: 1000 }
  validate :valid_award_decision

  private

  def valid_award_decision
    errors.add(:month, 'must be the first day of a completed month') if month && (month.day != 1 || month.end_of_month >= Date.current)
    errors.add(:decision, 'can only accept a Quality review') if decision == 'accept' && criterion != 'quality'
  end
end
