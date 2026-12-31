require File.expand_path('../test_helper', __dir__)

class TicketJourneyDeveloperAwardStreakTest < ActiveSupport::TestCase
  test 'same-gate pass resets only that gate and does not change legacy return events' do
    pairs = [['Review', 'Returned'], ['Returned', 'Review'], ['Review', 'Returned'],
      ['Returned', 'Feedback'], ['Feedback', 'Returned'], ['Returned', 'Review'],
      ['Review', 'Ready to Merge'], ['Ready to Merge', 'Review'], ['Review', 'Returned']]
    transitions = pairs.each_with_index.map { |(from, to), i| { journal_id: i + 1, journal_detail_id: i + 1, from_status: from, to_status: to } }
    result = TicketJourney::DeveloperAwardStreak.calculate(:internal, transitions)
    assert_equal 2, result[:C2][:maximum]
    assert_equal 1, result[:C2][:current]
    assert_equal [7], result[:C2][:passes]
    assert_equal 1, result[:C1][:current]
    assert_equal 4, TicketJourney::ReturnCount.events(:internal, transitions).size
  end

  test 'a skipped forward gate and repeated final gate do not invent reset evidence' do
    pairs = [['Review', 'Returned'], ['Returned', 'Review'], ['Review', 'Final Check'],
      ['Done / Closed', 'Returned'], ['Returned', 'Done / Closed'], ['Done / Closed', 'Returned']]
    transitions = pairs.each_with_index.map { |(from, to), i| { journal_id: i + 1, journal_detail_id: i + 1, from_status: from, to_status: to } }
    result = TicketJourney::DeveloperAwardStreak.calculate(:internal, transitions)
    assert_nil result[:C2][:maximum]
    assert_nil result[:C5][:maximum]
    assert result[:C2][:unknown]
  end
end
