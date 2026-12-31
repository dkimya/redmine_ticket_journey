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

  test 'D2 recognizes separate same-day assignment and scheduling for the approved 14760 pattern' do
    history = [event(153218, '2026-11-10 10:18:50', owner(nil, '1914')),
      event(153219, '2026-11-10 10:19:42', due(nil, '2026-11-10')),
      event(153254, '2026-11-10 15:44:08', status('1', '3')),
      event(153360, '2026-11-10 20:57:38', status('3', '32')),
      event(153632, '2026-11-12 22:11:19', status('32', '5'))]
    @statuses['32'] = Status.new('Review')
    t = timeline(time('2026-11-10 10:18:31'), '1914', '5', '2026-11-10', history)
    endpoint = time('2026-11-12 22:11:19')
    opening = t.anchor(endpoint, '1914', endpoint_id: 153632)
    assert_equal 'D2', opening[:rule]
    assert_equal 153218, opening[:journal_id]
    assert_equal 153219, opening[:scheduling_journal_id]
    assert_equal [153219, 153254, 153360], opening[:corroboration]
    assert_equal [2, 0, 2], t.measure(opening, endpoint, endpoint_id: 153632).values_at(:gross, :hold, :net)
  end

  test 'D2 rejects separate next-day, retrospective, cancelled and hold-crossing scheduling' do
    assigned = event(1, '2026-11-10 09:00', owner(nil, '7'))
    work = event(4, '2026-11-11 10:00', status('1', '3'))
    done = event(6, '2026-11-12', status('3', '5'))
    cases = [
      [assigned, event(2, '2026-11-11 09:00', due(nil, '2026-11-12')), work, done],
      [assigned, work, event(5, '2026-11-11 11:00', due(nil, '2026-11-12')), done],
      [assigned, event(2, '2026-11-10 10:00', due(nil, '2026-11-12')),
        event(3, '2026-11-10 15:00', due('2026-11-12', nil)), event(7, '2026-11-11 09:00', due(nil, '2026-11-12')), work, done],
      [assigned, event(2, '2026-11-10 10:00', status('1', '11')),
        event(3, '2026-11-10 11:00', status('11', '1')), event(7, '2026-11-10 12:00', due(nil, '2026-11-12')), work, done]
    ]
    cases.each do |history|
      t = timeline(time('2026-11-10'), '7', '5', '2026-11-12', history)
      assert_nil t.error
      assert_nil t.anchor(time('2026-11-12'), '7', endpoint_id: 6)
    end
  end

  test 'D2 never reuses scheduling from a previous owner tenure' do
    history = [event(1, '2026-11-10 09:00', owner(nil, '7')),
      event(2, '2026-11-10 10:00', due(nil, '2026-11-12')),
      event(3, '2026-11-10 11:00', owner('7', '8')),
      event(4, '2026-11-10 12:00', owner('8', '7')),
      event(5, '2026-11-11', status('1', '3')), event(6, '2026-11-12', status('3', '5'))]
    t = timeline(time('2026-11-10'), '7', '5', '2026-11-12', history)
    assert_nil t.error
    assert_nil t.anchor(time('2026-11-12'), '7', endpoint_id: 6)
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

  test 'archived ticket with deleted historical status outside reporting month does not block census' do
    @statuses['7'] = Status.new('Archived')
    census = Age::Census.new(first_day: @day.beginning_of_month, last_day: @day, owner_ids: ['7'], statuses: @statuses, complete: true)
    TicketJourneyPeriodicTickets.stubs(:row).returns({ done: false, current_status_name: 'Archived' })
    census.add(candidate(10638, '2025-07-20', '7', nil), owner_values('7'), [
      event(82963, '2025-07-23 06:29:51', status('2', '16')),
      event(82964, '2025-07-23 06:30:04', status('16', '2')),
      event(133258, '2026-05-29', status('2', '7'))])
    census.add(candidate(2, '2026-11-20', '34', @day), owner_values('7'), [event(140000, '2026-11-21', status('33', '34'))])
    report = census.report('7', empty_completion_report)
    assert report[:complete]
    assert_equal 10, report[:actual]
    assert_equal 0, report[:unresolved_count]
    archived = report[:ledger].find { |row| row[:id] == 10638 }
    assert_equal 'Outside reporting cohort excluded', archived[:cohort]
    assert_equal [{ status_id: '16', journal_ids: [82963, 82964] }], archived[:unknown_statuses]
  end

  test 'unknown status in measured tenure or at RED remains unresolved with journal evidence' do
    census = Age::Census.new(first_day: @day.beginning_of_month, last_day: @day, owner_ids: ['7'], statuses: @statuses, complete: true)
    TicketJourneyPeriodicTickets.stubs(:row).returns({ done: false, current_status_name: 'Pending' })
    census.add(candidate(3, '2026-11-20', '34', @day), owner_values('7'), [
      event(10, '2026-11-21', status('33', '16')), event(11, '2026-11-22', status('16', '34'))])
    census.add(candidate(4, '2026-11-20', '16', @day), owner_values('7'), [event(12, '2026-11-21', status('33', '16'))])
    report = census.report('7', empty_completion_report)
    assert_not report[:complete]
    assert_equal 2, report[:unresolved_count]
    assert_match /final owner tenure: ID 16/, report[:ledger].first[:reason]
    assert_match /report end: ID 16/, report[:ledger].last[:reason]
  end

  test 'unknown status in prior owner tenure or after RED is not a final tenure defect' do
    t = timeline(time('2026-11-01'), '7', '16', @day, [
      event(1, '2026-11-02', status('1', '16')), event(2, '2026-11-03', status('16', '33')),
      event(3, '2026-11-04', owner('8', '7')), event(4, '2026-11-05', status('33', '34')),
      event(5, '2026-12-01', status('34', '16'))])
    cutoff = @day.in_time_zone.end_of_day
    assert_nil t.error
    assert_equal [{ status_id: '16', journal_ids: [1, 2] }], t.unknown_statuses(cutoff)
    assert_empty t.unknown_statuses(cutoff, owner: '7')
    assert_equal '34', t.state_at(cutoff)[:status]
  end

  private

  def candidate(id, created_on, status_id, due_date)
    Struct.new(:id, :subject, :project_id, :tracker, :created_on, :status_id, :due_date)
      .new(id, 'Synthetic ticket', 1, Struct.new(:name).new('Bug'), time(created_on), status_id, due_date)
  end

  def owner_values(value)
    [Struct.new(:custom_field, :value).new(Struct.new(:id).new(57), value)]
  end

  def empty_completion_report
    { tickets: { sets: { 'actual' => [] } }, metrics: { 'owner_dtc' => { rows: [] } } }
  end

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
