require File.expand_path('../test_helper', __dir__)

class TicketJourneyDeveloperAwardTest < ActiveSupport::TestCase
  setup do
    @rules = TicketJourney::DeveloperAward
    @config = @rules.config({})
    @actual = { 'delivery' => 90, 'quality' => 80, 'efficiency' => 1.2, 'age' => 12.5 }
  end

  test 'Hadi V01HA example and inclusive redlines use unrounded values' do
    assert @rules.valid_config?(@config)
    result = @rules.score(@actual, @config, delivered_count: 10)
    assert_equal 84, result[:total]
    assert_equal [36, 24, 16, 8], result[:criteria].values.map { |item| item[:points] }
    redlines = { 'delivery' => 60, 'quality' => 70, 'efficiency' => 1, 'age' => 20 }
    assert_equal 'Pass', @rules.score(redlines, @config, delivered_count: 10)[:eligibility]
    assert_equal 'Ineligible', @rules.score(redlines.merge('delivery' => 59.999), @config, delivered_count: 10)[:eligibility]
    assert_equal 'Ineligible', @rules.score(redlines.merge('age' => 20.001), @config, delivered_count: 10)[:eligibility]
  end

  test 'capped metrics, same-day zero and missing data are distinct' do
    actual = { 'delivery' => 120, 'quality' => 100, 'efficiency' => 2, 'age' => 0 }
    assert_equal 100, @rules.score(actual, @config, delivered_count: 1)[:total]
    assert_nil @rules.ratio(0, 0)
    pending = @rules.score(actual, @config, delivered_count: 1, unavailable: { 'age' => 'Missing history' })
    assert_nil pending[:total]
    assert_equal 'Pending', pending[:eligibility]
    breach = @rules.score(actual.merge('quality' => 69), @config, delivered_count: 1, unavailable: { 'age' => 'Missing history' })
    assert_equal 'Ineligible', breach[:eligibility]
    assert_nil breach[:total]
  end

  test 'optional thresholds and invalid settings' do
    config = @rules.config('award_minimum_tickets' => '5', 'award_minimum_score' => '80')
    assert @rules.valid_config?(config)
    assert_equal 'Pending', @rules.score(@actual, config, delivered_count: 4)[:eligibility]
    assert_equal 'Ineligible', @rules.score(@actual.merge('quality' => 70, 'delivery' => 60), config, delivered_count: 6)[:eligibility]
    %w[NaN Infinity -1 41].each { |value| assert_not @rules.valid_config?(@rules.config('award_delivery_weight' => value)) }
    assert_not @rules.valid_config?(@rules.config('award_age_target' => '21'))
    assert_not @rules.valid_config?(@rules.config('award_minimum_tickets' => '0.5'))
    assert_not @rules.valid_config?(@rules.config('award_minimum_score' => '101'))
  end

  test 'quality breaks exact ties and unresolved ties and missing scores hold selection' do
    owner = Struct.new(:id)
    first = @rules.score(@actual, @config, delivered_count: 10).merge(owner: owner.new(1))
    second = @rules.score(@actual.merge('delivery' => 87, 'quality' => 84), @config, delivered_count: 10).merge(owner: owner.new(2))
    assert_equal first[:total], second[:total]
    ranked = @rules.rank([first, second])
    assert_equal 2, @rules.leader(ranked)[:owner].id
    tied = second.merge(owner: owner.new(3))
    assert_nil @rules.leader(@rules.rank([first, second, tied]))[:owner]
    pending = @rules.score(@actual.merge('quality' => nil), @config, delivered_count: 10).merge(owner: owner.new(4))
    assert_nil @rules.leader(@rules.rank([second, pending]))[:owner]
  end
end
