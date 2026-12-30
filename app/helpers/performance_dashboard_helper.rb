module PerformanceDashboardHelper
  PERIODIC_TICKET_COLUMNS = {
    'id' => 'Ticket', 'project' => 'Project', 'subject' => 'Subject', 'tracker' => 'Tracker',
    'priority' => 'Priority', 'owner' => 'Current Owner', 'status' => 'Status at RED',
    'due' => 'Current Due Date', 'weight' => 'CW (Points)', 'assigned_on' => 'Work Ready Date',
    'todo_on' => 'Latest To-Do for Current Owner', 'category' => 'Category',
    'completion' => 'Last Completion by RED', 'extraordinary' => 'Extraordinary Reasons'
  }.freeze

  def periodic_ticket_detail_columns
    return PERIODIC_TICKET_COLUMNS unless @ad_hoc && params[:detail_options] == '1'

    selected = Array(params[:detail_columns])
    PERIODIC_TICKET_COLUMNS.select { |key, _label| key == 'id' || selected.include?(key) }
  end

  def periodic_ticket_detail_cell(key, row, issue)
    case key
    when 'project' then issue.project.name
    when 'priority' then issue.priority&.name.presence || 'Unknown'
    when 'status'
      safe_join(["@RED: #{row[:status_name].presence || 'Unknown'}",
                 "Now: #{TicketJourneyPeriodicTickets.current_status(row).presence || 'Unknown'}"], tag.br)
    when 'assigned_on', 'todo_on'
      day = row[key.to_sym]
      day ? format_date(day) : 'Not recorded'
    when 'category' then row[:category] ? TicketJourneyPeriodicTickets::LABELS.fetch(row[:category]) : 'Outside expectation'
    when 'extraordinary' then Array(row[:extraordinary_reasons]).join('; ').presence || 'None recorded'
    else performance_detail_cell(key, row, issue)
    end
  end

  def periodic_time_mix_params(scope, filters = {})
    periodic_time_params({ metric: 'time_mix', mix_scope: scope }.merge(filters))
  end

  def periodic_time_mix_link(label, scope, filters = {})
    performance_drilldown_link label, performance_dashboard_path(@project, **periodic_time_mix_params(scope, filters))
  end

  def periodic_time_mix_name(key, value)
    case key
    when :activity_id then @time_mix_activities[value] || "Activity ##{value.presence || 'unavailable'}"
    when :user_id then @time_mix_users[value] || "User ##{value.presence || 'unavailable'}"
    when :category then { 'expected_done' => 'Completed expected work', 'expected_unfinished' => 'Unfinished expected work',
      'other' => 'Other Work', 'archived' => 'Archived — paid effort without delivery credit',
      'ongoing' => 'Ongoing — paid effort outside delivery package',
      'excluded' => 'On-Hold — outside delivery package', 'unclassified' => 'Ticket Owner unavailable' }[value] || value
    else value
    end
  end

  def periodic_time_mix_color(key, value)
    return performance_owner_color(value) if key == :user_id
    colors = %w[#0072b2 #009e73 #d55e00 #7b2cbf #c62828 #a45d00 #56b4e9 #7a6a8b]
    index = @time_mix_activities.keys.sort.index(value) || 0
    colors[index % colors.size]
  end

  def periodic_time_mix_gradient(groups, total, key: :activity_id)
    return '#e7edf3' unless total && total.positive?
    offset = 0.0
    stops = groups.map do |group|
      first = offset
      offset += group[:report][:total].to_f * 100 / total
      "#{periodic_time_mix_color(key, group[:key])} #{first}% #{offset}%"
    end
    "conic-gradient(#{stops.join(', ')})"
  end
  def performance_return_metric_note(report, adjusted: false, emphasize_direction: false)
    return 'Unavailable — missing or hidden Return Reason; known non-merge incidents are only a partial count.' if adjusted && report[:unknown].positive?
    return 'Not applicable — no tickets in this population; 0 return incidents.' if report[:population].to_i.zero? && report[:open].to_i.zero?
    return 'Not applicable — no returned tickets; 0 return incidents.' if report[:returned].zero?
    description = adjusted ? 'Non-merge incidents / all returned tickets, including merge-only tickets' : 'All incidents / returned tickets'
    direction = emphasize_direction ? content_tag(:strong, 'Lower is better') : 'Lower is better'
    safe_join([description, direction], ' · ')
  end

  def periodic_time_params(overrides = {}, ids: @selected_owner_ids, **context)
    periodic_ticket_params({ tab: 'time', time_bucket: @time_bucket&.iso8601, time_group: @time_group }.merge(overrides).merge(context), ids: ids)
  end

  def periodic_time_link(label, metric, ids = @selected_owner_ids, **options)
    performance_drilldown_link label, performance_dashboard_path(@project,
      **periodic_time_params({ metric: metric }, ids: ids)), **options
  end

  def periodic_time_number(value, key)
    return 'N/A' if value.nil?

    precision = { 'efficiency' => 3, 'daily_hours' => 2 }.fetch(key, 1)
    return '≈0' if !value.zero? && value.abs < 0.5 * 10**(-precision)

    number_with_precision(value, precision: precision, strip_insignificant_zeros: true)
  end

  def periodic_time_metric_tip(key)
    {
      'owner_dtc' => 'Mean calendar days from the first recorded To Do for the current Ticket Owner in their uninterrupted assignment to ticket closure. Compares with the separate Last Owner DTC target when configured.',
      'dtc' => 'Mean calendar days from the ticket’s first recorded To Do, regardless of owner, to ticket closure. Includes Other Done.',
      'priority_dtc' => 'Ticket Total DTC for completed tickets with current Urgent or Immediate priority.',
      'ticket_cost' => 'Matching completed tickets with positive PM estimates and available time data. Plan sums PM estimates. Actual sums all contributors’ visible direct lifetime hours through the report end date, including earlier work.',
      'expected_done_hours' => 'Matching completed expected tickets with positive PM estimates and available owner-time data. Plan is the configured owner share of their PM estimates. Actual is the selected owner’s logged hours dated within the report period on those tickets. Earlier work is outside actual. Low or zero period hours alone do not establish an effort saving.',
      'other_hours' => 'Owner hours dated within the period on tickets outside the owner’s expected package, including work on other owners’ tickets. Archived, Ongoing and On-Hold hours are disclosed separately. Plan is zero. Extra Work classification requires full expected delivery.',
      'total_hours' => 'All visible scoped hours booked to the selected owner within the period, including Archived, Ongoing and On-Hold effort. Plan is configured workdays multiplied by daily hours. Unlinked time and tickets outside the report scope are excluded.',
      'daily_hours' => 'Scoped owner hours divided by configured owner-workdays. Plan is configured daily hours. Hours logged on nonworking days remain in the numerator.',
      'efficiency' => 'Matching expected tickets, including unfinished work, with usable weights, positive estimates and available owner time. Plan is portfolio weight divided by the owner share of estimates. Actual is delivered expected weight divided by owner period hours on the whole matching portfolio. Zero actual hours gives N/A.'
    }.fetch(key)
  end

  def periodic_time_class(key, entry)
    return 'performance-neutral' if entry[:deviation].nil?
    if %w[total_hours daily_hours].include?(key)
      percent = entry[:deviation][:percent]
      return 'performance-neutral' if percent.nil?
      return 'performance-good' if percent.abs < 10
      return 'periodic-time-warning' if percent.abs <= 50

      return 'performance-bad'
    end
    if key == 'other_hours'
      return 'periodic-time-warning' if entry[:extra_hours].to_f.positive? && entry[:unplanned_hours].to_f.positive?
      return 'performance-good' if entry[:extra_hours].to_f.positive?
    end
    value = entry[:deviation][:value]
    return 'performance-neutral' if value.zero?
    return 'performance-good' if value.positive?
    return 'periodic-time-warning' if key == 'ticket_cost' && entry[:deviation][:percent] && entry[:deviation][:percent] >= -@estimate_allowance
    'performance-bad'
  end

  def periodic_time_deviation(key, entry)
    return 'N/A' if entry[:deviation].nil?
    if key == 'other_hours' && entry[:extra_hours].to_f.positive?
      return 'Mixed Extra / Unplanned Work' if entry[:unplanned_hours].to_f.positive?
      return "+#{periodic_time_number(entry[:extra_hours], key)} Extra Work"
    end
    value = entry[:deviation][:value]
    "#{'+' if value.positive?}#{periodic_time_number(value, key)}"
  end

  def periodic_time_trend_series(keys)
    labels = {
      'ticket_cost' => ['Ticket Cost (Actual)', 'Ticket Cost (Estimation)'],
      'efficiency' => ['Delivered Expected Complexity Weight / Owner Hour (Actual)',
                       'Delivered Expected Complexity Weight / Owner Hour (Plan)']
    }
    series = keys.each_with_index.map do |key, index|
      { key: key, kind: :actual, label: periodic_time_dtc_series_label(key, :actual) || labels[key]&.first || TicketJourneyPeriodicTime::METRICS.fetch(key).first,
        metric: key, ids: @selected_owner_ids, color: %w[#0072b2 #a45d00 #00865e][index % 3], dashed: false,
        points: @periodic_time_trends.map { |point| { date: point[:date], start: point[:start], value: point[:report][:metrics][key][:actual] } } }
    end
    keys.each_with_index do |key, index|
      series << { key: key, kind: :plan, label: periodic_time_dtc_series_label(key, :plan) || labels[key]&.last || "#{TicketJourneyPeriodicTime::METRICS[key].first} — Plan",
        metric: key, ids: @selected_owner_ids, color: %w[#0072b2 #a45d00 #00865e][index % 3], dashed: true,
        points: @periodic_time_trends.map { |point| { date: point[:date], start: point[:start], value: point[:report][:metrics][key][:plan] } } }
    end
    series
  end

  def periodic_time_dtc_series_label(key, kind)
    name, unit, = TicketJourneyPeriodicTime::METRICS.fetch(key)
    "#{name} (#{kind.to_s.titleize})" if unit == 'days'
  end

  def periodic_ticket_params(overrides = {}, ids: @selected_owner_ids)
    performance_report_owner_params(ids).merge(dashboard_type: 'periodic', rsd: @period_start.iso8601,
      red: @period_end.iso8601, as_of: @date.iso8601).merge(overrides)
  end

  def periodic_ticket_link(label, metric, ids = @selected_owner_ids, **options)
    performance_drilldown_link label, performance_dashboard_path(@project,
      **periodic_ticket_params({ metric: metric }, ids: ids)), **options
  end

  def periodic_deviation(value, percentage: false)
    return 'N/A' if value.nil?

    content_tag(:span, "#{'+' if value.positive?}#{performance_number(value)}#{'%' if percentage}",
      class: value.positive? ? 'performance-good' : (value.negative? ? 'performance-bad' : 'performance-neutral'))
  end

  def periodic_summary_link(report, key, measure, ids = @selected_owner_ids)
    periodic_ticket_link(performance_number(report[:summaries].fetch(key).fetch(measure)), key, ids)
  end

  def periodic_trend_series(report, measure, ids = @selected_owner_ids, owner: nil)
    definitions = [['expected', 'Expected', '#0072b2'], ['completed', 'Completed from Expectation', '#00865e']]
    if owner.nil? && ids.size == 1
      definitions << ['completed_with_other', 'Completed from Expectation + Other Done', '#aab2bd']
    end
    definitions.map do |kind, label, color|
      { label: [owner&.name, label].compact.join(' — '), toggle_id: ('other-done' if kind == 'completed_with_other'),
        owner_id: owner&.id&.to_s, owner_name: owner&.name,
        color: owner ? performance_owner_color(owner.id) : color,
        dashed: kind == 'expected', ids: ids, metric: "trend_#{kind}",
        points: report[:trends].map { |point| { date: point[:date], value: point.fetch("#{kind}_#{measure}".to_sym) } } }
    end
  end

  def qa_dashboard_link(label, metric, **filters)
    performance_drilldown_link(label, performance_dashboard_path(@project, **@qa_params.merge(qa_detail: metric, **filters)))
  end

  def qa_ticket_link(issue)
    performance_drilldown_link("##{issue.id} #{issue.subject}", issue_path(issue))
  end

  def qa_review_history_link(issue, event, label = format_time(event[:at]))
    return label unless @qa_review_journal_ids.include?(event[:journal_id])

    performance_drilldown_link(label, issue_path(issue, anchor: "change-#{event[:journal_id]}"),
      title: 'View ticket history entry')
  end

  def qa_ticket_count_link(rows, metric, show_weight: true, **filters)
    count = TicketJourneyQaDashboardSummary.ticket_count(rows)
    label = show_weight ? "#{count} (#{performance_number(TicketJourneyQaDashboardSummary.ticket_weight(rows))} CW)" : count
    qa_dashboard_link(label, metric, **filters)
  end

  def qa_queue_count_cells(rows, assignee: nil)
    filters = assignee ? { qa_queue_assignee: assignee } : {}
    gates = rows.group_by { |row| TicketJourneyQaReport::GATE_ROLES.fetch(row[:status]) }
    cells = TicketJourneyQaDashboardSummary::ROLES.map do |role|
      content_tag(:td, qa_ticket_count_link(gates.fetch(role, []), 'queue', qa_gate: role, **filters))
    end
    cells << content_tag(:td, qa_ticket_count_link(rows, 'queue', **filters))
    safe_join(cells)
  end

  def qa_number_link(value, metric, **filters)
    return 'N/A' if value.nil?

    qa_dashboard_link(performance_number(value), metric, **filters)
  end

  def qa_signed_points(value)
    return '0' if value.zero?

    "#{value.positive? ? '+' : '−'}#{performance_number(value.abs)}"
  end

  def qa_score_component(value, metric, weight)
    return 'N/A' if value.nil?

    signed_points = qa_signed_points(value)
    color = value.positive? ? 'performance-good' : ('performance-bad' if value.negative?)
    path = performance_dashboard_path(@project, **@qa_params.merge(qa_detail: metric))
    tip = "Scored #{performance_number(value.abs / weight.abs.to_f)} CW × (#{qa_signed_points(weight)}) = #{signed_points} points"
    safe_join([
      performance_drilldown_link(signed_points, path, class: color),
      performance_tip(tip)
    ], ' ')
  end

  def performance_drilldown_link(label, path, **options)
    if @performance_access_levels
      query = Rack::Utils.parse_nested_query(URI.parse(path).query)
      metric = query['qa_detail'] || query['metric']
      if metric
        tab = query.fetch('tab', 'tickets')
        mode = query.fetch('dashboard_type', query['ad_hoc'] == '1' ? 'periodic' : 'live')
        mode = query['rsd'].present? ? 'periodic' : 'live' if query['ad_hoc'] == '1' && query.key?('rsd')
        return label.to_s unless performance_detail_visible?(metric, tab, mode)
      end
    end
    title = [options[:title] || 'View tickets', 'Opens in a new tab'].join(' · ')
    link_to label, path, options.merge(target: '_blank', rel: 'noopener', title: title)
  end

  def performance_time_params(overrides = {})
    performance_report_owner_params.merge(tab: 'time', as_of: @date.iso8601, time_month: @time_month&.iso8601).merge(overrides)
  end

  def performance_time_link(label, metric, ids = @selected_owner_ids)
    performance_drilldown_link label, performance_dashboard_path(@project, **performance_report_owner_params(ids), tab: 'time', as_of: @date.iso8601, metric: metric)
  end

  def performance_time_heading(label, key)
    direction = @time_sort == key && @time_direction == 'asc' ? 'desc' : 'asc'
    marker = @time_sort == key ? (@time_direction == 'asc' ? ' ▲' : ' ▼') : ''
    link_to "#{label}#{marker}", performance_dashboard_path(@project, **performance_time_params(time_sort: key, time_direction: direction))
  end

  def performance_time_hours(value)
    value.nil? ? 'Unavailable' : "#{performance_number(value)} h"
  end

  def performance_time_state(value, threshold, inclusive: true)
    return 'performance-return-unavailable' if value.nil? || value.zero?
    return 'performance-return-positive' if value.positive?
    exceeded = inclusive ? value <= -threshold : value < -threshold
    exceeded ? 'performance-return-negative' : 'performance-return-warning'
  end

  def performance_time_gradient(counts)
    total = counts.sum
    return '#dce5ef' if total.zero?
    offset = 0.0
    stops = counts.each_with_index.map do |count, index|
      first = offset
      offset += count * 100.0 / total
      "#{TicketJourneyPerformanceTime::COLORS[index]} #{first}% #{offset}%"
    end
    "conic-gradient(#{stops.join(', ')})"
  end

  def performance_owner_color(owner_id)
    # Use distinct palette slots within the selection instead of hashing user IDs
    # to hues, which can put two selected developers in almost the same color.
    palette = %w[#0072B2 #D55E00 #009E73 #7B2CBF #C62828 #00838F #A63A79 #6B5B00 #34495E #8B4513 #5151C7 #7B8D00]
    ids = Array(@selected_owner_ids).map(&:to_s).uniq.sort_by(&:to_i)
    index = ids.index(owner_id.to_s) || owner_id.to_i % palette.size
    palette[index] || "hsl(#{((index - palette.size) * 137.508 + 25) % 360}, 65%, 35%)"
  end

  def performance_y_axis_title(label)
    content_tag(:text, label, class: 'performance-y-axis-title', x: 16, y: 135,
      transform: 'rotate(-90 16 135)', 'text-anchor': 'middle')
  end

  def performance_leaderboard_geometry(points, keys:, scale_values:, percent:)
    values = points.flat_map { |point| keys.map { |key| point[key] } }.compact + scale_values.compact
    peak = [values.max.to_f, percent ? 10.0 : 1.0].max
    unit = 10.0 ** Math.log10(peak).floor
    # Choose a nearby readable ceiling instead of rounding the tick step first,
    # which can create excessive headroom (211 points previously rounded to 400).
    levels = { 1.0 => 4, 2.0 => 4, 3.0 => 3, 4.0 => 4, 5.0 => 5, 6.0 => 3, 8.0 => 4, 10.0 => 5 }
    levels = levels.merge(1.25 => 5, 1.5 => 3, 2.5 => 5) if percent
    level = levels.keys.sort.find { |value| value * unit >= peak }
    maximum = level * unit
    intervals = levels.fetch(level)
    geometry = performance_return_trend_geometry(points, keys: keys, maximum: maximum)
    step = maximum / intervals
    geometry.merge(step: step, ticks: (0..intervals).map { |index| index * step })
  end

  def periodic_trend_date_label_rows(positions)
    # Reserve the first row for both endpoints. Nearby dates can use the second row.
    minimum_gap = 88
    last_position_by_row = [nil, nil]
    positions.each_with_index.map do |position, index|
      row = if index.zero? || index == positions.size - 1
        0
      else
        last_position_by_row.each_index.find do |candidate|
          previous = last_position_by_row[candidate]
          (previous.nil? || position - previous >= minimum_gap) &&
            (candidate == 1 || positions.last - position >= minimum_gap)
        end
      end
      last_position_by_row[row] = position unless row.nil?
      row
    end
  end

  def performance_return_trend_geometry(points, keys: [:ratio], maximum: nil, scale_values: [], minimum: 1.0)
    values = points.flat_map { |point| keys.map { |key| point[key] } }.compact + scale_values.compact
    # Zero baseline with a numeric scale that expands to include every value.
    peak = [values.max.to_f, minimum].max
    if maximum
      step = maximum / 4.0
    else
      step = 10.0 ** Math.log10(peak / 4.0).floor
      step *= [1, 2, 5, 10].find { |factor| factor * step >= peak / 4.0 }
      maximum = step * 4
    end
    series = keys.map do |key|
      points.each_with_index.map do |point, index|
        value = point[key]
        { x: 90 + index * 680.0 / [points.size - 1, 1].max,
          y: value.nil? ? nil : 235 - value / maximum * 200, index: index }
      end
    end
    { maximum: maximum, step: step, series: series }
  end

  def performance_consecutive_returns_definition
    'Each return from the same stage as the previous return adds 1 consecutive return. Counts accumulate across stages. Example: Feedback → Feedback → Final Check → Final Check = 2 consecutive returns.'
  end

  def performance_return_params(overrides = {})
    return periodic_ticket_params({ tab: 'returns', trend_date: @trend_date&.iso8601 }.merge(overrides)) if @periodic_returns
    performance_report_owner_params.merge(tab: 'returns', as_of: @date.iso8601).merge(overrides)
  end

  def performance_return_link(label, metric, ids = @selected_owner_ids, **options)
    if @periodic_returns
      return performance_drilldown_link label, performance_dashboard_path(@project,
        **periodic_ticket_params({ tab: 'returns', metric: metric }, ids: ids)), **options
    end
    performance_drilldown_link label, performance_dashboard_path(@project, **performance_report_owner_params(ids), tab: 'returns', as_of: @date.iso8601, metric: metric), **options
  end

  def performance_return_heading(label, key)
    direction = @return_sort == key && @return_direction == 'asc' ? 'desc' : 'asc'
    marker = @return_sort == key ? (@return_direction == 'asc' ? ' ▲' : ' ▼') : ''
    link_to "#{label}#{marker}", performance_dashboard_path(@project, **performance_return_params(return_sort: key, return_direction: direction))
  end

  def performance_return_gradient(keys, report, denominator)
    return '#e7edf3' if denominator.zero?
    offset = 0.0
    stops = keys.each_with_index.map do |key, index|
      first = offset
      offset += report[:sets].fetch(key).size * 100.0 / denominator
      color = keys.size == 3 ? ['#00bc87', '#008fff', '#f65362'][index] : TicketJourneyPerformanceReturns::COLORS[index]
      "#{color} #{first}% #{offset}%"
    end
    "conic-gradient(#{stops.join(', ')})"
  end
  def performance_owner_params(ids = @selected_owner_ids)
    ids.size == 1 ? { owner_id: ids.first } : { owner_ids: ids }
  end

  def performance_report_owner_params(ids = @selected_owner_ids)
    context = performance_owner_params(ids)
    return context unless @ad_hoc

    context.merge(@ad_hoc_params, @ad_hoc_selections.slice(:tester_ids))
  end

  def ad_hoc_section_params(section)
    context = @ad_hoc ? @ad_hoc_params.merge(@ad_hoc_selections) : { ad_hoc: '1' }
    if @performance_tab != 'qa'
      context = context.except(:owner_id, :owner_ids).merge(performance_owner_params)
    elsif @qa_tester_ids.present?
      context[:tester_ids] = @qa_tester_ids
    end
    context[:tab] = section unless section == 'tickets'
    context[:calculate] = '1' if section == 'qa' && (params[:calculate] == '1' || @selected_owner_ids.present?)
    context
  end

  def performance_comparison_link(value, metric, ids)
    performance_drilldown_link value, performance_dashboard_path(@project, **performance_report_owner_params(ids), as_of: @date.iso8601, metric: metric)
  end

  def performance_comparison_heading(label, key)
    direction = @comparison_sort == key && @comparison_direction == 'asc' ? 'desc' : 'asc'
    marker = @comparison_sort == key ? (@comparison_direction == 'asc' ? ' ▲' : ' ▼') : ''
    link_to "#{label}#{marker}", performance_dashboard_path(@project, **performance_report_owner_params,
      as_of: @date.iso8601, comparison_sort: key, comparison_direction: direction)
  end
  def performance_sort_heading(label, key)
    active = @sort == key
    next_direction = active && @direction == 'asc' ? 'desc' : 'asc'
    marker = active ? (@direction == 'asc' ? ' ▲' : ' ▼') : ''
    link_to "#{label}#{marker}", performance_dashboard_path(@project, **performance_detail_params(sort: key, direction: next_direction)),
      title: "Sort #{label} #{next_direction == 'asc' ? 'ascending' : 'descending'}#{@group_by ? ' within each selected group' : ' across all results'}"
  end

  def performance_detail_params(overrides = {})
    if @periodic_tickets
      context = { metric: @metric, trend_date: @trend_date&.iso8601,
        sort: @sort, direction: @direction, group_by: @group_by }
      if @ad_hoc && params[:detail_options] == '1'
        context.merge!(detail_options: '1', detail_columns: periodic_ticket_detail_columns.keys)
      end
      return periodic_ticket_params(context).merge(overrides)
    end
    performance_report_owner_params.merge(as_of: @date.iso8601, metric: @metric, sort: @sort,
      direction: @direction, group_by: @group_by, detail_options: '1',
      detail_columns: @detail_columns).merge(overrides)
  end

  def performance_detail_cell(key, row, issue)
    case key
    when 'id' then link_to "##{issue.id}", issue_path(issue)
    when 'project' then link_to issue.project.name, project_path(issue.project)
    when 'subject' then issue.subject
    when 'tracker' then issue.tracker.name
    when 'priority' then issue.priority&.name || 'Not set'
    when 'estimate' then issue.estimated_hours.nil? ? 'Not set' : "#{number_with_precision(issue.estimated_hours, precision: 2)} h"
    when 'spent'
      if User.current.allowed_to?(:view_time_entries, issue.project)
        "#{number_with_precision(@detail_spent_hours.fetch(issue.id, 0), precision: 2)} h"
      else
        'Unavailable'
      end
    when 'owner' then row[:owner_name]
    when 'status' then row[:status_name].presence || 'Unknown'
    when 'due' then row[:due] ? format_date(row[:due]) : 'Not set'
    when 'weight' then row[:missing_weight] ? 'Unavailable' : performance_number(row[:weight])
    when 'completion' then row[:delivered_at] ? format_date(row[:delivered_at]) : 'Not recorded'
    end
  end

  def performance_detail_column_tip(key)
    {
      'subject' => 'The current ticket title is Redmine’s Subject field.',
      'priority' => 'Current ticket priority, not a historical priority snapshot.',
      'estimate' => 'Current Redmine Estimated time (PM estimate) in hours; not Ticket Owner Estimation.',
      'spent' => 'Lifetime visible time entries logged directly against this ticket, in hours. No child rollups or report-date cutoff. Restricted users may see partial totals; no time-view permission shows Unavailable.'
    }[key]
  end

  def performance_current_issues_path
    # Hand off the whole matching set, not just the current page. Native issue
    # visibility still applies; no historical owner/status filter is reapplied.
    issues_path(set_filter: '1', f: ['issue_id', 'status_id'],
      op: { issue_id: '=', status_id: '*' },
      v: { issue_id: [@matching_issue_ids.join(',')], status_id: [''] },
      c: ['id', 'project', 'subject', 'status', "cf_57", 'due_date', "cf_70"], group_by: '')
  end
  def performance_detail_link(label, metric)
    performance_drilldown_link label, performance_dashboard_path(@project, **performance_report_owner_params, as_of: @date.iso8601, metric: metric),
            title: "View tickets: #{TicketJourneyPerformance::DETAIL_LABELS.fetch(metric)}", class: 'performance-detail-link'
  end
  def performance_number(value)
    value.nil? ? 'N/A' : number_with_precision(value, precision: 1, strip_insignificant_zeros: true)
  end

  def performance_percent(numerator, denominator)
    denominator.positive? ? numerator.to_f * 100 / denominator : nil
  end

  def performance_tip(text)
    content_tag(:span, 'ⓘ', title: text, tabindex: 0, class: 'performance-tip', 'aria-label': text)
  end
end
