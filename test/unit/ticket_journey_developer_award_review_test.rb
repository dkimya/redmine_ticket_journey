require File.expand_path('../test_helper', __dir__)

class TicketJourneyDeveloperAwardReviewTest < ActiveSupport::TestCase
  Decision = Struct.new(:id, :criterion, :issue_id, :decision)

  setup do
    @first = Date.new(2020, 1, 1)
    @last = @first.end_of_month
    @config = TicketJourney::DeveloperAward.config({})
    @good = { id: 1, weight: 5.0, missing_weight: false, estimate: 4, time_allowed: true,
      delivered_at: @first + 8, owner_todo_on: @first, return_count: 0, repeat_count: 0, events: [] }
    @flag = @good.merge(id: 2, weight: 8.0, owner_todo_on: nil, return_count: 4, repeat_count: 3,
      events: Array.new(4) { { merge_conflict: false } })
    @missing = @good.merge(id: 3, weight: 0.0, missing_weight: true, estimate: nil)
    @time = { tickets: { sets: { 'expected' => [@good, @flag, @missing], 'completed' => [@good, @flag] } },
      metrics: { 'efficiency' => { actual: 1.3, rows: [@good, @flag], delivered_weight: 13.0, actual_effort: 10 },
        'owner_dtc' => { actual: 8, rows: [@good] } },
      sets: { 'efficiency_excluded' => [@missing], 'owner_dtc_excluded' => [@flag] } }
    @returns = TicketJourneyPerformanceReturns.summarize([@good, @flag])
  end

  test 'only criterion-specific approved exceptions affect adjusted scores' do
    entry = build([decision(1, 'delivery', 3), decision(2, 'efficiency', 3), decision(3, 'age', 2), decision(4, 'quality', 2)])
    assert_nil entry[:raw][:total]
    assert_equal 'Pending', entry[:raw][:criteria]['age'][:check]
    assert_equal 50, entry[:raw][:criteria]['quality'][:actual]
    assert_equal 100, entry[:criteria]['quality'][:actual]
    assert_equal 8, entry[:criteria]['age'][:actual]
    assert_equal 'Pass', entry[:criteria]['age'][:check]
    assert_equal 2, entry[:completed][:count]
    assert_equal 2, entry[:expected][:count]
    assert_equal 1, entry[:returns][:population]
    assert_equal 3, entry[:raw][:expected][:count]
    assert_equal [1, 2], entry[:completed_ids]
    assert_not entry[:pending_escalation]
    assert entry[:total]
  end

  test 'acceptance retains original Quality and reopen restores pending review' do
    accepted = build([decision(1, 'quality', 2, 'accept')])
    assert_equal 50, accepted[:criteria]['quality'][:actual]
    assert_not accepted[:pending_escalation]
    reopened = build([decision(1, 'quality', 2, 'accept'), decision(2, 'quality', 2, 'reopen')])
    assert reopened[:pending_escalation]
    assert_equal 50, reopened[:criteria]['quality'][:actual]
  end

  test 'scope or time permission gaps cannot be waived and healthy tickets cannot be excluded' do
    history = [decision(1, 'age', 2), decision(2, 'quality', 1), decision(3, 'efficiency', 3)]
    restricted = build(history, scope: { 'tickets' => {} })
    assert_empty restricted[:exclusions]
    assert_nil restricted[:total]
    time_gap = build(history, time_available: false)
    assert_equal 'Pending', time_gap[:criteria]['efficiency'][:check]
    assert_equal 'Pending', time_gap[:criteria]['age'][:check]
    assert_equal 50, time_gap[:criteria]['quality'][:actual]
  end

  test 'excluding all unmeasurable age tickets does not invent an average' do
    @time[:metrics]['owner_dtc'] = { actual: nil, rows: [] }
    @time[:sets]['owner_dtc_excluded'] = [@good, @flag]
    entry = build([decision(1, 'age', 1), decision(2, 'age', 2)])
    assert_equal 'Pending', entry[:criteria]['age'][:check]
    assert_nil entry[:criteria]['age'][:actual]
  end

  test 'V10HA preview never substitutes legacy DTC or applies historical exclusions' do
    entry = TicketJourney::DeveloperAwardReview.build_v10ha_preview(@time, @returns, owner_id: '1',
      first_day: @first, last_day: @last, scope_differences: {}, time_available: true, quality_complete: true,
      efficiency_coverage: { status: 'Verified', reason: nil })
    assert_equal 'Ineligible', entry[:quality_gate][:check]
    assert_equal [2], entry[:quality_gate][:ids]
    assert_nil entry[:criteria]['age'][:actual]
    assert_equal 'Pending', entry[:criteria]['age'][:check]
    assert_nil entry[:total]
    assert_equal 'Ineligible', entry[:eligibility]
    assert_empty entry[:decision_history]
    assert_empty entry[:exclusions]
    assert entry[:review_items].select { |item| item[:actionable] }.all? { |item| item[:criterion] == 'quality' }
  end

  test 'V10HA QA acceptance is evidence specific and never waives the gate' do
    args = { owner_id: '1', first_day: @first, last_day: @last, scope_differences: {}, time_available: true, quality_complete: true,
      efficiency_coverage: { status: 'Verified', reason: nil } }
    preview = ->(history) { TicketJourney::DeveloperAwardReview.build_v10ha_preview(@time, @returns, **args, history: history) }
    flag = preview.call([])[:pending_qa].first
    record = Struct.new(:id, :issue_id, :decision, :evidence_digest).new(1, 2, 'accept', flag[:evidence_digest])
    reviewed = preview.call([record])
    assert_empty reviewed[:pending_qa]
    assert_equal 'Ineligible', reviewed[:quality_gate][:check]
    assert_equal 50, reviewed[:criteria]['quality'][:actual]
    record.evidence_digest = '0' * 64
    assert_equal [2], preview.call([record])[:pending_qa].map { |item| item[:issue_id] }
  end

  test 'V10HA incomplete time visibility suppresses the partial rate, points, and eligibility decision' do
    @time[:tickets][:sets] = { 'expected' => [@good], 'completed' => [@good] }
    @time[:sets] = { 'efficiency_excluded' => [], 'owner_dtc_excluded' => [] }
    @time[:metrics]['efficiency'] = { actual: 6.49, rows: [@good], delivered_weight: 5, actual_effort: 0.77 }
    returns = TicketJourneyPerformanceReturns.summarize([@good])
    args = { owner_id: '1', first_day: @first, last_day: @last, scope_differences: {}, time_available: true,
      quality_complete: true, net_age: { actual: 8, complete: true, rows: [@good], ledger: [] } }
    verified = TicketJourney::DeveloperAwardReview.build_v10ha_preview(@time, returns, **args,
      efficiency_coverage: { status: 'Verified', reason: nil })
    assert_equal 'Pass', verified[:eligibility]
    assert_equal 20, verified[:criteria]['efficiency'][:points]
    blocked = TicketJourney::DeveloperAwardReview.build_v10ha_preview(@time, returns, **args,
      efficiency_coverage: { status: 'Incomplete', reason: 'Time-entry coverage not verified.' })
    assert_equal 'Pending', blocked[:eligibility]
    assert_nil blocked[:total]
    assert_nil blocked[:criteria]['efficiency'][:actual]
    assert_nil blocked[:criteria]['efficiency'][:points]
    assert_nil blocked[:raw][:criteria]['efficiency'][:actual]
    assert_equal 'Pending', blocked[:criteria]['efficiency'][:check]
    assert_equal 6.49, blocked[:efficiency][:actual], 'retain the authorized visible source for diagnosis only'
    assert_equal 'Time-entry coverage not verified.', blocked[:criteria]['efficiency'][:reason]
    unverified = TicketJourney::DeveloperAwardReview.build_v10ha_preview(@time, returns, **args)
    assert_nil unverified[:criteria]['efficiency'][:points]
  end

  private

  def decision(id, criterion, issue_id, action = 'exclude')
    Decision.new(id, criterion, issue_id, action)
  end

  def build(history, scope: {}, time_available: true)
    TicketJourney::DeveloperAwardReview.build(@time, @returns, owner_id: '1', first_day: @first, last_day: @last,
      config: @config, history: history, scope_differences: scope, time_available: time_available)
  end
end
