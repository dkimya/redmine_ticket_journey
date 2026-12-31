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

  test 'V10HA has fixed thresholds separate from legacy settings and a nonwaivable gate' do
    config = @rules.v10ha_config
    assert @rules.valid_config?(config)
    assert_equal 93, config['award_delivery_limit']
    assert_equal 60, config['award_quality_limit']
    assert_equal 100, config['award_delivery_target']
    assert_equal 100, config['award_quality_target']
    assert_equal 60, @config['award_delivery_limit']
    pass = @rules.v10ha_quality_gate([{ id: 1, return_count: 3, events: Array.new(3) }], complete: true)
    assert_equal 'Pass', pass[:check]
    assert_equal 0, pass[:count]
    fail = @rules.v10ha_quality_gate([{ id: 1, return_count: 4, events: Array.new(4) }] * 2, complete: false)
    assert_equal 'Ineligible', fail[:check]
    assert_equal [1], fail[:ids]
    assert_equal 1, fail[:count]
    unknown = @rules.v10ha_quality_gate([], complete: false)
    assert_equal 'Pending', unknown[:check]
    assert_nil unknown[:count]
    boundary = { 'delivery' => 93, 'quality' => 60, 'efficiency' => 1, 'age' => 20 }
    assert_equal 'Pass', @rules.score(boundary, config, delivered_count: 1, quality_gate: pass)[:eligibility]
    assert_equal 'Ineligible', @rules.score(boundary.merge('delivery' => 92.999), config, delivered_count: 1, quality_gate: pass)[:eligibility]
    assert_equal 'Ineligible', @rules.score(boundary.merge('quality' => 59.999), config, delivered_count: 1, quality_gate: pass)[:eligibility]
    example = @rules.score(@actual, config, delivered_count: 1, quality_gate: pass)
    assert_equal 84, example[:total]
    assert_equal 'Ineligible', example[:eligibility]
    pending = @rules.score(boundary, config, delivered_count: 1, quality_gate: unknown)
    assert pending[:total]
    assert_equal 'Pending', pending[:eligibility]
    rejected = @rules.score(boundary.merge('quality' => nil, 'age' => nil), config, delivered_count: 1, quality_gate: fail)
    assert_nil rejected[:total]
    assert_equal 'Ineligible', rejected[:eligibility]
  end

  test 'V10HA baseline setter configuration requires three explicit distinct IDs' do
    assert_equal [12, 34, 56], @rules.v10ha_baseline_setters('award_v10ha_baseline_setter_ids' => '12, 34 56')
    ['', '12,34', '12,12,56', 'Ali,Hadi,Hoda', '12,34,0'].each do |value|
      assert_empty @rules.v10ha_baseline_setters('award_v10ha_baseline_setter_ids' => value)
    end
  end

  test 'V10HA October and November sample arithmetic reconciles independent report inputs' do
    config = @rules.v10ha_config
    owner = Struct.new(:id)
    pass = { check: 'Pass' }
    fail = { check: 'Ineligible' }
    samples = [
      [1, 119, 140, 11, 12, '1.956', 163, 14, pass, '90.09', 'Ineligible'],
      [2, 186, 186, 11, 17, '1.901', 261, 21, pass, '87.46', 'Pass'],
      [3, 153, 153, 13, 14, '1.959', 166, 19, pass, '97.86', 'Pass'],
      [4, 381, 399, 27, 37, '2.809', 584, 37, fail, '86.42', 'Ineligible']
    ]
    entries = samples.map do |id, completed, expected, first_pass, population, efficiency, days, count, gate, score, eligibility|
      actual = { 'delivery' => Rational(completed * 100, expected), 'quality' => Rational(first_pass * 100, population),
        'efficiency' => efficiency, 'age' => Rational(days, count) }
      result = @rules.score(actual, config, delivered_count: population, quality_gate: gate)
      assert_equal score, format('%.2f', result[:total].to_f)
      assert_equal eligibility, result[:eligibility]
      result.merge(owner: owner.new(id))
    end
    october = @rules.rank(entries.first(2))
    assert_equal 1, october.first[:owner].id
    assert_equal 2, @rules.leader(october)[:owner].id
  end
end
