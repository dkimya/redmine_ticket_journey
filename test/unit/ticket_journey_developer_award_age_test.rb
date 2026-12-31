require File.expand_path('../test_helper', __dir__)

class TicketJourneyDeveloperAwardAgeTest < ActiveSupport::TestCase
  Age = TicketJourney::DeveloperAwardAge
  Status = Struct.new(:name)
  Detail = Struct.new(:property, :prop_key, :old_value, :value)
  JournalEntry = Struct.new(:id, :created_on, :details)

  setup do
    @statuses = { '1' => Status.new('New'), '33' => Status.new('To-Do'), '34' => Status.new('Pending'),
      '11' => Status.new('On-Hold'), '2' => Status.new('In Progress'), '3' => Status.new('Feedback'),
      '5' => Status.new('Done / Closed') }
    @day = Date.new(2026, 11, 30)
  end

  test 'P2 creation and P1 recorded To-Do include same-day zero' do
    created = time('2026-11-24')
    t = timeline(created, '7', '5', nil, [event(1, '2026-11-30', status('33', '5'))])
    assert_nil t.error
    opening = t.anchor(time('2026-11-30'), '7', endpoint_id: 1)
    assert_equal 'P2', opening[:rule]
    assert_equal 6, t.measure(opening, time('2026-11-30'), endpoint_id: 1)[:net]
    same_day = timeline(time('2026-11-30'), '7', '5', nil,
      [event(1, '2026-11-30 09:00', status('1', '33')), event(2, '2026-11-30 10:00', status('33', '5'))])
    opening = same_day.anchor(time('2026-11-30 10:00'), '7', endpoint_id: 2)
    assert_equal 'P1', opening[:rule]
    assert_equal 0, same_day.measure(opening, time('2026-11-30 10:00'), endpoint_id: 2)[:net]
  end

  test 'P3 uses uninterrupted final owner transfer and ignores later owner changes' do
    t = timeline(time('2026-11-01'), '9', '5', nil,
      [event(1, '2026-11-10', owner('8', '7')), event(2, '2026-11-30', status('33', '5')),
       event(3, '2026-12-01', owner('7', '9'))])
    state = t.state_at(time('2026-11-30'), endpoint_id: 2)
    assert_equal '7', state[:owner]
    opening = t.anchor(time('2026-11-30'), '7', endpoint_id: 2)
    assert_equal 'P3', opening[:rule]
    assert_equal 20, t.measure(opening, time('2026-11-30'), endpoint_id: 2)[:net]
  end

  test 'D1 fixed hold example keeps Pending days chargeable' do
    t = timeline(time('2026-05-01'), '7', '5', '2026-11-30', [
      event(1, '2026-05-05', owner('8', '7')),
      event(2, '2026-05-07', status('34', '11')),
      event(3, '2026-11-27', status('11', '34')),
      event(4, '2026-11-30', status('34', '5'))])
    opening = t.anchor(time('2026-11-30'), '7', endpoint_id: 4)
    assert_equal 'D1', opening[:rule]
    assert_equal [209, 204, 5], t.measure(opening, time('2026-11-30'), endpoint_id: 4).values_at(:gross, :hold, :net)
  end

  test 'D2 requires scheduling plus subsequent work and progress' do
    history = [event(1, '2026-11-10', owner('8', '7'), due(nil, '2026-11-12')),
      event(2, '2026-11-11', status('1', '3')), event(3, '2026-11-12', status('3', '5'))]
    t = timeline(time('2026-11-01'), '7', '5', '2026-11-12', history)
    opening = t.anchor(time('2026-11-12'), '7', endpoint_id: 3)
    assert_equal 'D2', opening[:rule]
    assert_equal [2, 3], opening[:corroboration]
    assert_equal 2, t.measure(opening, time('2026-11-12'), endpoint_id: 3)[:net]
    unsupported = timeline(time('2026-11-01'), '7', '5', '2026-11-12',
      [history.first, event(3, '2026-11-12', status('1', '5'))])
    assert_nil unsupported.anchor(time('2026-11-12'), '7', endpoint_id: 3)
  end

  test 'historical Pending survives later reschedule and closure; atomic owner and status changes' do
    t = timeline(time('2026-11-01'), '7', '5', '2026-12-05', [
      event(1, '2026-11-06', owner('8', '7'), status('1', '34')),
      event(2, '2026-12-01', due('2026-11-30', '2026-12-05')),
      event(3, '2026-12-04', status('34', '5'))])
    cutoff = @day.in_time_zone.end_of_day
    assert_equal ['7', '34', @day], t.state_at(cutoff).values_at(:owner, :status, :due)
    opening = t.anchor(cutoff, '7')
    assert_equal 'D1', opening[:rule]
    assert_equal 24, t.measure(opening, cutoff)[:net]
  end

  test 'prior-owner and same-day holds deduct zero; ambiguous discontinuities do not score' do
    t = timeline(time('2026-11-01'), '7', '5', nil, [
      event(1, '2026-11-03', status('11', '33')), event(2, '2026-11-05', owner('8', '7')),
      event(3, '2026-11-06 10:00', status('33', '11')), event(4, '2026-11-06 16:00', status('11', '33')),
      event(5, '2026-11-10', status('33', '5'))])
    opening = t.anchor(time('2026-11-10'), '7', endpoint_id: 5)
    # A subsequent return to To-Do does not restart an established opening.
    assert_equal 'P3', opening[:rule]
    assert_equal 5, t.measure(opening, time('2026-11-10'), endpoint_id: 5)[:gross]
    assert_equal 0, t.measure(opening, time('2026-11-10'), endpoint_id: 5)[:hold]
    bad = timeline(time('2026-11-01'), '7', '5', nil, [event(1, '2026-11-02', status('33', '34'))])
    assert_match /Discontinuous/, bad.error
  end

  private

  def time(value)
    Time.zone.parse(value)
  end

  def event(id, at, *details)
    JournalEntry.new(id, time(at), details)
  end

  def status(old, new_value)
    Detail.new('attr', 'status_id', old, new_value)
  end

  def owner(old, new_value)
    Detail.new('cf', '57', old, new_value)
  end

  def due(old, new_value)
    Detail.new('attr', 'due_date', old, new_value)
  end

  def timeline(created_at, current_owner, current_status, current_due, history)
    Age::Timeline.new(created_at: created_at, current: { owner: current_owner, status: current_status, due: current_due },
      history: history, statuses: @statuses)
  end
end
