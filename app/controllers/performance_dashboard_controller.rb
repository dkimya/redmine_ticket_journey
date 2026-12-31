require 'digest'

class PerformanceDashboardController < ApplicationController
  before_action :find_project
  before_action :authorize
  before_action :authorize_performance_dashboard, only: [:index, :qa_correction, :qa_reason_assignment]
  menu_item :performance_dashboard
  helper :queries
  helper_method :performance_tab_visible?, :performance_section_visible?, :performance_detail_visible?
  helper_method :developer_award_allowed?, :developer_award_source_link?, :performance_ad_hoc_visible?
  helper_method :performance_mode_visible?

  def developer_award_resolution
    return render_403 unless developer_award_allowed?(@project) && User.current.allowed_to?(:manage_developer_award_decisions, @project)
    return render_403 if params[:policy] == 'V10HA'
    return render_404 if request.format.csv? || Array(params[:owner_ids]).empty?
    @award_decision_request = true
    developer_award
  end

  def developer_award_baseline
    return render_403 unless developer_award_allowed?(@project) && v10ha_baseline_setter?
    return render_404 unless params[:policy] == 'V10HA' && request.format.html? && Array(params[:owner_ids]).any?
    @award_baseline_request = true
    developer_award
  end

  def developer_award_v10ha_review
    return render_403 unless developer_award_allowed?(@project) && User.current.allowed_to?(:manage_developer_award_v10ha_reviews, @project)
    return render_404 unless params[:policy] == 'V10HA' && request.format.html? && Array(params[:owner_ids]).any?
    @award_v10ha_review_request = true
    developer_award
  end

  def developer_award
    return render_403 unless developer_award_allowed?(@project)
    response.headers['Cache-Control'] = 'private, no-store'
    @developer_award = true
    @dashboard_type = 'periodic'
    @performance_tab = 'time'
    @periodic_time = @periodic_returns = true
    month = params[:month].presence || Date.current.prev_month.strftime('%Y-%m')
    return render_error(message: 'Choose a completed calendar month.', status: 422) unless month.is_a?(String) && month.match?(/\A\d{4}-\d{2}\z/)
    @period_start = Date.iso8601("#{month}-01")
    @period_end = @period_start.end_of_month
    return render_error(message: 'Choose a completed calendar month.', status: 422) if @period_end >= Date.current
    @date = @period_end
    @award_month = month
    @award_policy = params[:policy].presence || 'V01HA'
    return render_404 unless %w[V01HA V10HA].include?(@award_policy)
    @award_v10ha_preview = @award_policy == 'V10HA'
    @award_can_manage = !@award_v10ha_preview && User.current.allowed_to?(:manage_developer_award_decisions, @project)
    @award_config = @award_v10ha_preview ? TicketJourney::DeveloperAward.v10ha_config : TicketJourney::DeveloperAward.config(performance_access_settings)
    return render_error(message: 'Developer of the Month settings are invalid. Contact an administrator.', status: 422) unless TicketJourney::DeveloperAward.valid_config?(@award_config)
    requested = Array(params[:owner_ids]).map(&:to_s).reject(&:blank?).uniq
    return render_404 unless requested.all? { |id| id.match?(/\A[1-9]\d*\z/) }
    prepare_developer_award_scope
    @owners = alphabetical_owners(User.active.where(id: Member.where(project_id: performance_project_ids).select(:user_id)))
    @selected_owner_ids = requested
    return render_404 if request.format.csv? && requested.empty?
    Rails.logger.info("Developer of the Month: calculating #{month} for #{requested.size} selected owners") if requested.any?
    render_periodic_tickets(requested)
  rescue Date::Error
    render_error(message: 'Choose a valid completed calendar month.', status: 422)
  end

  def index
    @performance_tab = params[:tab].presence || TicketJourney::PerformanceAccess::TABS.keys.find { |tab| performance_tab_visible?(tab) }
    return render_403 unless @performance_tab
    return render_404 unless TicketJourney::PerformanceAccess::TABS.key?(@performance_tab)
    return render_403 unless performance_tab_visible?(@performance_tab)
    @performance_access_levels = performance_levels(@performance_tab)
    return render_403 if @performance_access_levels.empty?

    @ad_hoc_tickets = @ad_hoc && @performance_tab == 'tickets'
    prepare_ad_hoc_report if @ad_hoc
    @metric = params[:metric].presence
    qa_detail = params[:qa_detail].presence if @performance_tab == 'qa'
    detail = @performance_tab == 'qa' ? qa_detail : @metric
    if detail
      required = TicketJourney::PerformanceAccess.detail_level(performance_access_settings, @performance_tab, @dashboard_type, detail)
      return render_404 unless required
      return render_403 unless @performance_access_levels.include?(required)
    end
    return render_qa if @performance_tab == 'qa'
    return render_404 if @metric == 'matching' && !@ad_hoc_tickets
    return render_404 if @metric == 'deadline_missed' && (@ad_hoc || @dashboard_type != 'periodic' || @performance_tab != 'tickets')
    @periodic_tickets = @dashboard_type == 'periodic' && @performance_tab == 'tickets'
    @periodic_returns = @dashboard_type == 'periodic' && @performance_tab == 'returns'
    @periodic_time = @dashboard_type == 'periodic' && @performance_tab == 'time'
    @return_mode = @dashboard_type == 'live' && @performance_tab == 'returns'
    @time_mode = @dashboard_type == 'live' && @performance_tab == 'time'
    labels = if @periodic_tickets
      TicketJourneyPeriodicTickets::LABELS
    elsif @periodic_returns
      TicketJourneyPeriodicReturns::LABELS
    elsif @periodic_time
      TicketJourneyPeriodicTime::LABELS
    elsif @time_mode
      TicketJourneyPerformanceTime::LABELS
    else
      @return_mode ? TicketJourneyPerformanceReturns::LABELS : TicketJourneyPerformance::DETAIL_LABELS
    end
    return render_404 if @metric && !labels.key?(@metric) && (@dashboard_type == 'periodic' || @metric != 'owner_changes')
    @date ||= params[:as_of].present? ? Date.iso8601(params[:as_of]) : Date.current
    raise ArgumentError if @date > Date.current
    @time_month = nil
    if @time_mode && %w[time_delivered time_delivered_excluded].include?(@metric)
      @time_month = Date.iso8601(params[:time_month].to_s)
      return render_404 unless TicketJourneyPerformance.completed_month_ends(@date).include?(@time_month)
    end
    requested_owners = Array(params[:owner_ids].presence || params[:owner_id]).map(&:to_s).reject(&:blank?).uniq
    requested_set = requested_owners.to_set
    return render_error(message: 'Review the Ad-Hoc filters and apply again.', status: 422) if @ad_hoc_invalid && @metric
    if @dashboard_type == 'periodic'
      return render_404 unless requested_owners.all? { |id| id.match?(/\A[1-9]\d*\z/) }

      @period_end ||= params[:red].present? ? Date.iso8601(params[:red]) : @date
      @period_start ||= params[:rsd].present? ? Date.iso8601(params[:rsd]) : @period_end.beginning_of_month
      raise ArgumentError if @period_start > @period_end || @period_end > Date.current

      # Initial Periodic navigation uses only the lightweight member selector.
      @owners = alphabetical_owners(User.active.where(id: Member.where(project_id: performance_project_ids).select(:user_id)))
      @selected_owner_ids = requested_owners.presence || [@owners.find { |user| user.id == User.current.id }&.id].compact.map(&:to_s)
      if @periodic_time && requested_owners.any? && ENV['REDMINE_PERIODIC_TIME_SQL_PROFILE'] == '1'
        return profile_periodic_time_sql { render_periodic_tickets(requested_owners) }
      end
      return render_periodic_tickets(requested_owners)
    end
    # Opening the menu must not scan issues or reconstruct journal history.
    # Project members seed the selector; calculated reports also discover former
    # owners from visible ticket history, retaining historical report links.
    if (requested_owners.empty? && !@metric) || @ad_hoc_invalid
      @owners = alphabetical_owners(User.active.where(id: Member.where(project_id: performance_project_ids).select(:user_id)))
      @owner = @owners.find { |user| user.id == User.current.id }
      @selected_owner_ids = requested_owners.presence || [@owner&.id].compact.map(&:to_s)
      @initial_load = true
      return render(:returns) if @return_mode
      return render(:time) if @time_mode
      return
    end
    @settings = Setting.plugin_redmine_ticket_journey
    @delivery_target = TicketJourney::PerformanceSettings.delivery_target(@settings)
    statuses = IssueStatus.all.index_by { |s| s.id.to_s }
    issues = performance_tracker_scope(Issue.visible(User.current).where(project_id: performance_project_ids))
                  .where('issues.created_on <= ?', @date.in_time_zone.end_of_day)
                  .select(Issue.column_names.reject { |name| name == 'description' }.map { |name| "issues.#{name}" })
                  .preload(:project, :tracker)
    issues = issues.preload(:priority) if @time_mode
    # Current Ticket Owner governs attribution; history is retained for audit.
    live_candidate_filter = live_candidate_filter_enabled?
    audit_dates = TicketJourneyPerformance.completed_month_ends(@date) if !@metric || @metric == 'owner_changes'
    legacy_candidates = candidate_issues(issues, requested_owners) if !live_candidate_filter || @metric
    discovery_scope = @metric ? legacy_candidates : issues
    if live_candidate_filter
      member_ids = Member.where(project_id: performance_project_ids).pluck(:user_id)
      active_member_ids = User.active.where(id: member_ids).pluck(:id).map(&:to_s)
      # Keep the original discovery population for detail links, but avoid
      # loading tickets whose visible owner cannot affect the picker/access.
      discovery_scope = TicketJourneyPerformance.owner_discovery_candidate_scope(discovery_scope,
        requested_owners - active_member_ids, member_ids: active_member_ids)
    end
    owner_ids = discover_owner_ids(discovery_scope)
    candidates = if live_candidate_filter
      TicketJourneyPerformance.live_candidate_scope(issues, requested_owners,
        audit_start: audit_dates&.first&.beginning_of_month, audit_end: audit_dates&.last)
    else
      legacy_candidates
    end
    candidates = apply_ad_hoc_query(candidates)
    issues = TicketJourneyPerformance.metric_scope(candidates, @metric, @date, end_of_day: !@ad_hoc)
    # Respect field visibility as well as issue visibility. Hidden owner data must
    # not become available through dashboard filtering or aggregates.
    rows = []
    @return_trend = @return_mode && !@metric ? TicketJourneyPerformanceReturns.trend_points(@date) : nil
    @delivery_trend = !@return_mode && !@time_mode && !@metric ? TicketJourneyPerformance.delivery_trend_points(@date) : nil
    @time_trend = @time_mode && !@metric ? TicketJourneyPerformanceTime.trend_points(@date) : nil
    @time_owner_trends = requested_owners.to_h { |id| [id, TicketJourneyPerformanceTimeTrends.points(@date)] } if @time_trend
    prepare_productivity_activity_filter if @time_trend
    prepare_work_rework(requested_owners, @date) if @time_trend
    @calendar = TicketJourney::WorkingCalendar.new(@settings) if @time_mode
    @time_owner_hours = {}
    @time_hours_fallback = Set.new
    @leaderboard_points = if !@time_mode && !@metric && requested_owners.size > 1
      requested_owners.to_h do |id|
        [id, @return_mode ? TicketJourneyPerformanceReturns.trend_points(@date) : TicketJourneyPerformance.delivery_trend_points(@date)]
      end
    end
    trend_start = (@return_trend || @delivery_trend)&.first&.fetch(:date)
    @owner_change_rows = nil
    if !@metric || @metric == 'owner_changes'
      @owner_change_start, @owner_change_end = audit_dates.first.beginning_of_month, audit_dates.last
      @owner_change_rows = []
      # Include owner changes during the first plotted month as well.
      trend_start = @owner_change_start - 1
    end
    scanned = 0
    scan_started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    # Query caching otherwise retains the SQL results of every batch until the
    # request ends, defeating bounded issue/history loading on large projects.
    Issue.uncached do
      issues.find_in_batches(batch_size: TicketJourneyPerformance::BATCH_SIZE) do |batch|
        # Earlier owner changes are necessary for exact month-end attribution.
        history_options = { include_return_reason: @return_mode }
        history_options[:include_owner_tenure] = true if @time_mode && @metric != 'owner_changes'
        history = TicketJourneyPerformance.history_for(batch.map(&:id), trend_start || @date, **history_options)
        field_values = TicketJourneyPerformance.batch_field_values(batch, field_ids: @return_mode ? [57, 66, 70] : [57, 70])
        if @time_mode && @metric != 'owner_changes'
          # Tickets kept only for the owner-change audit have no ticket-based
          # Time contribution. Personal logged-user trends still run their
          # independent project-wide aggregate in prepare_time_owner_trends.
          time_batch = if live_candidate_filter
            batch.select do |issue|
              owner = field_values.fetch(issue.id).find { |value| value.custom_field.id == 57 }
              owner && requested_set.include?(owner.value.to_s)
            end
          else
            batch
          end
          time_entries = TicketJourneyPerformanceTime.hours_for(time_batch.map(&:id), @date, by_activity: !@metric)
          logged_owners = TicketJourneyPeriodicTime.verified_logged_owners(time_batch, history, @time_month || @date)
          if !@metric || (!@ad_hoc && %w[time_overdue time_sv time_balance].include?(@metric))
            owner_hours = TicketJourneyPerformanceTime.owner_hours_for(time_batch.map(&:id), requested_owners, @date, by_day: true)
          end
          time_projects = time_batch.map(&:project).uniq(&:id).to_h { |project| [project.id, User.current.allowed_to?(:view_time_entries, project)] }
        end
        batch.each do |issue|
          scanned += 1
          visible_values = field_values.fetch(issue.id)
          next unless visible_values.any? { |v| v.custom_field.id == 57 }
          if @owner_change_rows
            changes = TicketJourneyPerformance.owner_changes_in(history.fetch(issue.id, []), @owner_change_start, @owner_change_end, requested_set)
            if changes.any?
              @owner_change_rows << { id: issue.id, subject: issue.subject, changes: changes }
            end
          end
          next if @metric == 'owner_changes'
          if live_candidate_filter
            owner = visible_values.find { |value| value.custom_field.id == 57 }
            next unless requested_set.include?(owner.value.to_s)
          end
          # Snapshot each month independently under the current-owner rule.
          # Only aggregate totals survive the batch.
          if @delivery_trend
            @delivery_trend.each_with_index do |point, point_index|
              historical_row = TicketJourneyPerformance.snapshot(issue, point[:date], statuses,
                history: history.fetch(issue.id, []), visible_values: visible_values,
                owner_value: visible_values.find { |value| value.custom_field.id == 57 }&.value.to_s)
              if historical_row && requested_set.include?(historical_row[:owner_id])
                TicketJourneyPerformance.add_delivery_trend_row!(point, historical_row, include_all_statuses: @ad_hoc_tickets)
                if @leaderboard_points
                  owner_point = @leaderboard_points.fetch(historical_row[:owner_id])[point_index]
                  TicketJourneyPerformance.add_delivery_trend_row!(owner_point, historical_row, include_all_statuses: @ad_hoc_tickets)
                end
              end
            end
          end
          trend_events = if @return_trend
            TicketJourneyPerformanceReturns.accumulate_trend!(@return_trend, issue,
              history.fetch(issue.id, []), statuses, @date, visible_values, requested_set, owner_points: @leaderboard_points)
          end
          if @time_trend
            classified_hours = nil
            entries = time_entries.fetch(issue.id, [])
            activity_entries = @productivity_activity_filter && entries.select { |_day, _hours, _name, id| @productivity_activity_filter.include?(id) }
            @time_trend.each_with_index do |point, point_index|
              snapshot = TicketJourneyPerformance.snapshot(issue, point[:date], statuses,
                history: history.fetch(issue.id, []), visible_values: visible_values,
                owner_value: visible_values.find { |value| value.custom_field.id == 57 }&.value.to_s)
              next unless snapshot && requested_set.include?(snapshot[:owner_id])
              hours = time_projects[issue.project_id] ? TicketJourneyPerformanceTime.spent(entries, point[:date]) : nil
              activity_hours = hours && activity_entries && TicketJourneyPerformanceTime.spent(activity_entries, point[:date])
              TicketJourneyPerformanceTime.add_productivity!(point, snapshot, hours, activity_hours: activity_hours)
              owner_entries = owner_hours.fetch([issue.id, snapshot[:owner_id].to_i], [])
              owner_spent = time_projects[issue.project_id] ? TicketJourneyPerformanceTime.spent(owner_entries, point[:date]) : nil
              TicketJourneyPerformanceTimeTrends.accumulate!(@time_owner_trends.fetch(snapshot[:owner_id])[point_index],
                snapshot, ticket_hours: hours, owner_hours: owner_spent, activity_hours: activity_hours)
              if @work_rework_months.any? && TicketJourneyPerformanceReturns.eligible?(snapshot)
                classified_hours ||= TicketJourneyWorkRework.classify(issue, history[issue.id], statuses, @date, time_entries[issue.id])
                TicketJourneyWorkRework.add!(@work_rework_months.fetch(snapshot[:owner_id]).fetch(point[:date]),
                  snapshot, classified_hours, owner_entries, point[:date], time_projects[issue.project_id])
              end
            end
          end
          snapshot_date = @time_month || @date
          row = TicketJourneyPerformance.snapshot(issue, snapshot_date, statuses,
            history: history.fetch(issue.id, []), visible_values: visible_values,
            owner_value: visible_values.find { |value| value.custom_field.id == 57 }&.value.to_s)
          next unless row
          if requested_set.include?(row[:owner_id])
            if @time_mode
              owner_dates = TicketJourneyPeriodicTime.completion_history(row, history.fetch(issue.id, []), statuses, snapshot_date,
                logged_owner_ids: logged_owners[issue.id])
              row.merge!(owner_dates.slice(:current_owner_todo_on, :owner_todo_on, :current_owner_todo_inferred, :owner_todo_inferred))
              row = TicketJourneyPerformanceTime.enrich(row, issue, snapshot_date, @calendar, time_entries[issue.id],
                time_projects[issue.project_id], time_daily_hours(row[:owner_id]))
              if owner_hours
                row = row.merge(owner_spent: time_projects[issue.project_id] ? TicketJourneyPerformanceTime.spent(owner_hours.fetch([issue.id, row[:owner_id].to_i], []), snapshot_date) : nil)
              end
              unless @metric
                if TicketJourneyPerformanceReturns.eligible?(row)
                  classified_hours ||= TicketJourneyWorkRework.classify(issue, history[issue.id], statuses, @date, time_entries[issue.id])
                  TicketJourneyWorkRework.add!(@work_rework.fetch(row[:owner_id]), row, classified_hours,
                    owner_hours.fetch([issue.id, row[:owner_id].to_i], []), @date, time_projects[issue.project_id])
                end
              end
              if @time_month
                reasons = []
                reasons << 'Set a positive visible Complexity Weight' if row[:missing_weight]
                reasons << 'Logged time unavailable under current permissions' if row[:spent].nil?
                reasons << 'No recorded completion date; inspect status history' unless row[:delivered_at]
                row = row.merge(exclusions: reasons)
              end
            end
            if @return_mode
              next unless TicketJourneyPerformanceReturns.eligible?(row)
              reason = visible_values.find { |value| value.custom_field.id == 66 }
              events = trend_events || TicketJourneyPerformanceReturns.events_for(issue, history.fetch(issue.id, []), statuses, @date,
                reason_value: reason&.value, reason_visible: !reason.nil?)
              row = row.merge(events: events, return_count: events.size, repeat_count: events.count { |event| event[:repeat] })
            end
            # Only compact sorting metadata survives the batch, not Issue objects.
            row = row.merge(project_id: issue.project_id, project_name: issue.project.name,
                            subject: issue.subject, tracker_name: issue.tracker.name) if @metric
            rows << row
          end
        end
      end
    end
    scan_label = @ad_hoc ? 'Performance candidate' : "Live #{@performance_tab.titleize}"
    Rails.logger.info("#{scan_label} scan: #{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - scan_started).round(3)}s " \
      "(mode=#{live_candidate_filter ? 'candidate' : 'full'}, scanned=#{scanned}, rows=#{rows.size})")
    TicketJourneyPerformanceReturns.finish_trend!(@return_trend) if @return_trend
    TicketJourneyPerformance.finish_delivery_trend!(@delivery_trend) if @delivery_trend
    TicketJourneyPerformanceTime.finish_trend!(@time_trend) if @time_trend
    member_ids ||= Member.where(project_id: performance_project_ids).pluck(:user_id)
    @owners = alphabetical_owners(User.active.where(id: (owner_ids.to_a + member_ids).uniq))
    # Active-only is a dropdown rule, not an access restriction. Resolve saved
    # links separately, but only for owners found on visible in-scope tickets.
    allowed_ids = (@owners.map { |u| u.id.to_s } + owner_ids.to_a).to_set
    return render_404 unless requested_owners.all? { |id| allowed_ids.include?(id) }
    @selected_owners = alphabetical_owners(User.where(id: requested_owners))
    @selected_owner_ids = @selected_owners.map { |u| u.id.to_s }
    @owner_label = @selected_owners.map(&:name).join(', ')
    @owner = @selected_owners.first
    unless @owner
      return render_404 if @metric
      return
    end
    @leaderboard_entries = if @leaderboard_points
      @selected_owners.map do |owner|
        points = @leaderboard_points.fetch(owner.id.to_s)
        TicketJourneyPerformanceReturns.finish_trend!(points) if @return_mode
        { owner: owner, points: points }
      end
    end
    return render_owner_changes if @metric == 'owner_changes'
    return render_returns(rows) if @return_mode
    return render_time(rows) if @time_mode
    @report = TicketJourneyPerformance.calculate(rows, @date, include_all_statuses: @ad_hoc_tickets, end_of_day: !@ad_hoc)
    ActiveRecord::Associations::Preloader.new(records: @selected_owners, associations: :custom_values).call unless @metric
    @target_details = @metric ? [] : %w[count weight].map do |kind|
      values = @selected_owners.map { |owner| monthly_target(@settings["performance_#{kind}_field_id"], owner) }
      {
        value: TicketJourneyPerformance.average_targets(values),
        owner_values: @selected_owners.each_with_index.to_h { |owner, index| [owner.id.to_s, values[index]] },
        missing_owners: @selected_owners.each_with_index.filter_map { |owner, index| owner.name if values[index].nil? }
      }
    end
    @targets = @target_details.map { |detail| detail[:value] }
    if @leaderboard_entries
      @leaderboard_entries.each { |entry| entry[:target] = @target_details[1][:owner_values][entry[:owner].id.to_s] }
    end
    TicketJourneyPerformance.finish_output_trend!(@delivery_trend, @selected_owners.size) if @delivery_trend
    rows_by_owner = rows.group_by { |row| row[:owner_id] } unless @metric
    @comparison = @metric ? [] : @selected_owners.map do |owner|
      owner_rows = rows_by_owner.fetch(owner.id.to_s, [])
      report = TicketJourneyPerformance.calculate(owner_rows, @date, include_all_statuses: @ad_hoc_tickets, end_of_day: !@ad_hoc)
      { owner: owner, report: report }
    end
    if @leaderboard_entries
      @leaderboard_entries.zip(@comparison).each do |entry, comparison|
        owner_rows = rows_by_owner.fetch(entry[:owner].id.to_s, [])
        entry[:report_month] = TicketJourneyPerformance.report_month_delivery(owner_rows, comparison[:report], @date,
          include_all_statuses: @ad_hoc_tickets)
      end
    end
    @comparison_sort = %w[owner open not_overdue started untouched open_weight not_overdue_weight started_weight untouched_weight stopped due_soon].include?(params[:comparison_sort]) ? params[:comparison_sort] : 'owner'
    @comparison_direction = params[:comparison_direction] == 'desc' ? 'desc' : 'asc'
    @comparison.sort_by! do |entry|
      key = @comparison_sort
      index = %w[open not_overdue started untouched].index(key.sub(/_weight\z/, ''))
      value = if key == 'owner'
                entry[:owner].name.downcase
              elsif index
                group = entry[:report][:groups][index]
                key.end_with?('_weight') ? TicketJourneyPerformance.weight(group) : group.size
              else
                entry[:report][key.to_sym]
              end
      [value, entry[:owner].id]
    end
    @comparison.reverse! if @comparison_direction == 'desc'
    if @selected_owners.size > 1
      # Compare mean monthly output per owner with mean monthly target per owner.
      # Keep zero-delivery owners in this denominator and retain contributor sets.
      @report[:monthly_count] /= @selected_owners.size.to_f
      @report[:monthly_weight] /= @selected_owners.size.to_f
    end
    if @metric
      @detail_title = TicketJourneyPerformance::DETAIL_LABELS.fetch(@metric)
      @group_by = TicketJourneyPerformance::DETAIL_GROUPS.key?(params[:group_by]) ? params[:group_by] : nil
      requested_columns = params[:detail_options] == '1' ? Array(params[:detail_columns]).map(&:to_s) : TicketJourneyPerformance::DEFAULT_DETAIL_COLUMNS
      @detail_columns = ['id'] + (TicketJourneyPerformance::DETAIL_COLUMNS.keys - ['id']).select { |key| requested_columns.include?(key) }
      @sort, @direction = TicketJourneyPerformance.detail_sort_options(@metric, params[:sort], params[:direction])
      owner_names = @selected_owners.to_h { |owner| [owner.id.to_s, owner.name] }
      detail_set = @report[:detail_sets].fetch(@metric).map { |row| row.merge(owner_name: owner_names[row[:owner_id]] || 'Unknown') }
      @detail_rows = TicketJourneyPerformance.sort_details(detail_set, @sort, @direction, group_by: @group_by)
      @matching_issue_ids = @detail_rows.map { |row| row[:id] }.uniq
      @group_totals = @detail_rows.group_by { |row| TicketJourneyPerformance.detail_group_key(row, @group_by) }.transform_values do |group|
        { count: group.size, weight: TicketJourneyPerformance.weight(group) }
      end
      @detail_count = @detail_rows.size
      @detail_weight = TicketJourneyPerformance.weight(@detail_rows)
      @page_count = [(@detail_count / 100.0).ceil, 1].max
      @page = [[params[:page].to_i, 1].max, @page_count].min
      @detail_rows = @detail_rows.slice((@page - 1) * 100, 100) || []
      @detail_issues = Issue.visible(User.current).where(project_id: performance_project_ids, id: @detail_rows.map { |row| row[:id] })
                            .includes(:project, :tracker, :priority).index_by(&:id)
      # A permission change during this request must not disclose a stale row.
      @detail_rows.select! { |row| @detail_issues.key?(row[:id]) }
      # One page-sized aggregate, only when selected. No child rollups or dates
      # inferred from the historical report; native time visibility is enforced.
      @detail_spent_hours = if @detail_columns.include?('spent')
        TimeEntry.visible(User.current).where(issue_id: @detail_issues.keys).group(:issue_id).sum(:hours)
      else
        {}
      end
      render :details
    end
  rescue ArgumentError
    message = if @ad_hoc
      'Choose a valid To date on or before today. From can be blank or on or before To.'
    elsif @dashboard_type == 'periodic'
      'Choose valid report dates: RSD must be on or before RED, and RED must be on or before today.'
    else
      'Choose a valid As of Date on or before today.'
    end
    render_error message: message, status: 422
  end

  def qa_correction
    @performance_tab = 'qa'
    @performance_access_levels = performance_levels('qa')
    return render_403 unless performance_section_visible?(:false_pass_audit) && performance_detail_visible?('false_passes')

    issue = Issue.visible(User.current).where(project_id: performance_project_ids)
      .joins(:tracker).where(trackers: { name: TicketJourneyQaReport::TECHNICAL_TRACKERS }).find(params[:issue_id])
    return render_403 unless qa_correction_allowed?(issue)
    return render_404 unless %w[exclude reinstate].include?(params[:decision])

    cutoff = qa_filters
    return render_404 unless cutoff

    issue.with_lock do
      field = issue.visible_custom_field_values.any? do |value|
        value.custom_field.id == TicketJourneyController::RETURN_REASON_CF_ID
      end
      return render_404 unless field

      statuses = IssueStatus.all.index_by { |status| status.id.to_s }
      history = TicketJourneyPerformance.history_for([issue.id], cutoff, include_return_reason: true)
      changes = TicketJourneyQaReport.changes(history.fetch(issue.id, []), statuses)
        .take_while { |change| change[:at] <= cutoff.in_time_zone.end_of_day }
      event = TicketJourneyQaReport.false_passes(changes, reason_visible: true).find do |entry|
        entry[:id].to_s == params[:journal_detail_id] && entry[:reason] == TicketJourneyQaReport::FALSE_PASS_REASON
      end
      return render_404 unless event

      records = TicketJourneyQaCorrection.where(issue_id: issue.id, journal_detail_id: event[:id])
      excluded = params[:decision] == 'exclude'
      if excluded == (records.order(:id).last&.excluded? || false)
        flash[:warning] = 'This return already has that scoring status.'
      else
        record = records.build(user_id: User.current.id, excluded: excluded, reason: params[:reason].to_s.strip)
        if record.save
          flash[:notice] = 'QA scoring correction saved.'
        else
          flash[:error] = record.errors.full_messages.to_sentence
        end
      end
    end
    redirect_to performance_dashboard_path(@project, **@qa_params, anchor: "qa-return-#{params[:journal_detail_id]}"),
      status: :see_other
  end

  def qa_reason_assignment
    @performance_tab = 'qa'
    @performance_access_levels = performance_levels('qa')
    return render_403 unless performance_section_visible?(:false_pass_audit) && performance_detail_visible?('false_passes')

    issue = Issue.visible(User.current).where(project_id: performance_project_ids)
      .joins(:tracker).where(trackers: { name: TicketJourneyQaReport::TECHNICAL_TRACKERS }).find(params[:issue_id])
    return render_403 unless qa_reason_assignment_allowed?(issue)
    cutoff = qa_filters
    return render_404 unless cutoff

    statuses = IssueStatus.all.index_by { |status| status.id.to_s }
    history = TicketJourneyPerformance.history_for([issue.id], cutoff, include_return_reason: true)
    changes = TicketJourneyQaReport.changes(history.fetch(issue.id, []), statuses).take_while { |change| change[:at] <= cutoff.in_time_zone.end_of_day }
    event = TicketJourneyQaReport.false_passes(changes, reason_visible: true, include_resolved: true).find do |entry|
      entry[:id].to_s == params[:journal_detail_id] && entry[:recorded_reason].nil?
    end
    return render_404 unless event

    error = TicketJourneyReturnReasonAssignment.assign(issue, detail_id: event[:id], reason: params[:return_reason], explanation: params[:explanation])
    flash[error ? :error : :notice] = error || 'Historical return reason saved.'
    redirect_to performance_dashboard_path(@project, **@qa_params, anchor: "qa-return-#{event[:id]}"), status: :see_other
  end

  private

  def authorize_performance_dashboard
    @ad_hoc = params[:ad_hoc] == '1'
    @dashboard_type = params[:dashboard_type].presence || (@ad_hoc ? 'periodic' : 'live')
    return render_404 unless %w[live periodic].include?(@dashboard_type)

    if action_name == 'index' && request.query_parameters.empty? && !@ad_hoc && !performance_mode_visible?('live')
      return redirect_to performance_dashboard_path(@project, dashboard_type: 'periodic') if performance_mode_visible?('periodic')
      return redirect_to performance_dashboard_path(@project, ad_hoc: '1') if performance_ad_hoc_visible?
    end
    return render_403 unless @ad_hoc ? performance_ad_hoc_visible? : performance_mode_visible?(@dashboard_type)
    return render_403 if action_name != 'index' && !performance_tab_visible?('qa')
  end

  def performance_mode_visible?(mode, project = @project)
    permission = { 'live' => :view_performance_live, 'periodic' => :view_performance_periodic }[mode]
    permission && User.current.allowed_to?(permission, project)
  end

  def performance_ad_hoc_visible?
    User.current.allowed_to?(:view_performance_ad_hoc, @project)
  end

  def prepare_ad_hoc_report
    @date = Date.iso8601(params.fetch(:red, params[:as_of].presence || Date.current.iso8601).to_s)
    raise ArgumentError if @date > Date.current

    from = params.fetch(:rsd, @dashboard_type == 'live' ? '' : @date.beginning_of_month.iso8601)
    @period_start = Date.iso8601(from.to_s) if from.present?
    raise ArgumentError if @period_start && @period_start > @date

    @dashboard_type = @period_start ? 'periodic' : 'live'
    @period_end = @date if @period_start
    @ad_hoc_selections = params.permit(:owner_id, owner_ids: [], tester_ids: []).to_h.symbolize_keys
    @query = IssueQuery.new(name: '_', project: @project)
    filters = params.permit(f: [], op: {}, v: {}).to_h
    fields = Array(filters[:f]).reject(&:blank?)
    operators = filters[:op] || {}
    values = filters[:v] || {}
    @query.filters = {}
    @ad_hoc_invalid = fields.any? do |field|
      operator = operators[field]
      filter_values = values[field]
      !Query.operators_by_filter_type.fetch(@query.type_for(field), []).include?(operator) ||
        (filter_values && (!filter_values.is_a?(Array) || !filter_values.all?(String)))
    end
    # Invalid or unavailable filters must never widen the report.
    @query.build_from_params(f: fields, op: operators, v: values) unless @ad_hoc_invalid
    @query.add_filter('status_id', '*') if fields.empty?
    @ad_hoc_invalid ||= !@query.valid?
    @ad_hoc_params = { ad_hoc: '1', rsd: @period_start&.iso8601 || '', red: @date.iso8601,
      **@query.as_params.slice(:f, :op, :v) }
  end

  def performance_tracker_scope(scope)
    return scope if @ad_hoc_tickets

    scope.joins(:tracker).where(trackers: { name: TicketJourneyPerformance::TRACKERS })
  end

  def apply_ad_hoc_query(scope)
    return scope unless @ad_hoc
    return scope.none if @ad_hoc_invalid
    ids = ad_hoc_issue_ids
    ids ? scope.where(id: ids) : scope
  end

  def ad_hoc_issue_ids
    return unless @ad_hoc
    return if @query.filters.all? { |field, filter| %w[status_id subproject_id].include?(field) && filter[:operator] == '*' }

    @ad_hoc_issue_ids ||= begin
      query = @query.dup
      query.add_filter('subproject_id', '*') unless query.has_filter?('subproject_id')
      query.base_scope.where(issues: { project_id: performance_project_ids }).reselect('issues.id')
    end
  end

  def render_qa
    cutoff = qa_filters
    return render_404 unless cutoff

    qa_roles = Role.where(name: TicketJourneyQaDashboardSummary::ROLES).pluck(:id, :name).to_h
    members = Member.joins(:member_roles).where(project_id: performance_project_ids,
      member_roles: { role_id: qa_roles.keys })
    @qa_testers = alphabetical_owners(User.active.where(id: members.select(:user_id)))
    return render_404 unless (@qa_tester_ids - @qa_testers.map(&:id)).empty?
    @qa_comparison_testers = @qa_tester_ids.empty? ? @qa_testers : @qa_testers.select { |tester| @qa_tester_ids.include?(tester.id) }
    memberships = members.distinct.pluck('members.user_id', 'member_roles.role_id', 'members.project_id')
    @qa_roles_by_tester = memberships.group_by(&:first)
      .transform_values { |pairs| pairs.map { |_user_id, role_id, _project_id| qa_roles.fetch(role_id) }.uniq }
    @qa_available_roles = @qa_tester_ids.empty? ? TicketJourneyQaDashboardSummary::ROLES :
      @qa_roles_by_tester.values_at(*@qa_tester_ids).compact.flatten.uniq

    if params[:calculate] == '1' && !@ad_hoc_invalid
      project_ids = if @qa_tester_ids.empty?
        performance_project_ids
      else
        memberships.filter_map { |user_id, _role_id, project_id| project_id if @qa_tester_ids.include?(user_id) }.uniq
      end
      @qa_report = TicketJourneyQaReport.new(project_ids: project_ids, user: User.current,
        finish: cutoff, start: @period_start, tester_ids: @qa_tester_ids, tester_roles: @qa_roles_by_tester,
        include_tasks: params[:qa_detail].blank?, listed_tester_ids: @qa_comparison_testers.map(&:id),
        issue_ids: ad_hoc_issue_ids).calculate
      @qa_summary_source = TicketJourneyQaDashboardSummary.new(@qa_report, roles: @qa_available_roles)
      return render_qa_detail if params[:qa_detail].present?

      @qa_summary = @qa_summary_source.calculate
      @qa_queue_groups = TicketJourneyQaDashboardSummary.queue_by_assignee(@qa_report.queue, @qa_comparison_testers.map(&:id))
      if @period_start
        @qa_trends = TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).map do |first, last|
          summary = @qa_summary_source.calculate(range: first..last)
          points = @qa_report.detected_field ? summary[:points] : summary[:points].merge(found: nil)
          { date: last, points: points, duration: summary[:duration], efficiency: summary[:efficiency] }
        end
      end
      @qa_correctable_projects = @qa_report.returns.map { |row| row[:issue] }.uniq(&:project_id)
        .select { |issue| qa_correction_allowed?(issue) }.map(&:project_id).to_set
      @qa_reason_assignable_projects = @qa_report.returns.map { |row| row[:issue] }.uniq(&:project_id)
        .select { |issue| qa_reason_assignment_allowed?(issue) }.map(&:project_id).to_set
      field = IssueCustomField.find_by(id: TicketJourneyController::RETURN_REASON_CF_ID)
      @qa_reason_choices = TicketJourney::ReturnReasonWorkflow.return_reason_field?(field) && field.field_format == 'list' && !field.multiple? ? field.possible_values : []
      actors = @qa_report.bugs.flat_map { |row| [row[:finder_id], row[:escape_actor]] }
      @qa_report.returns.each { |row| actors.concat([row[:event][:pass][:user_id], *row[:audit].map(&:user_id), *Array(row[:event][:reason_assignment_history]).map(&:user_id)]) }
      prepare_qa_review_history(actors)
      @qa_report.tested.each { |row| actors.concat(row[:verdicts].map(&:last)) }
      @qa_actors = User.where(id: actors.compact.uniq).index_by(&:id)
    end
    render :qa
  end

  def prepare_qa_review_history(actors)
    entries = @qa_report.returns.flat_map do |row|
      [row[:event], row[:event][:pass], row[:event][:prior_reason]].compact.map do |event|
        [event[:journal_id], row[:issue].project]
      end
    end.to_h
    @qa_review_journal_ids = Journal.where(id: entries.keys.compact).filter_map do |journal|
      if !journal.private_notes? || journal.user_id == User.current.id ||
          User.current.allowed_to?(:view_private_notes, entries.fetch(journal.id))
        actors << journal.user_id
        journal.id
      end
    end.to_set
  end

  def render_qa_detail
    metric = params[:qa_detail]
    return render_404 unless TicketJourneyQaDashboardSummary::METRICS.key?(metric)

    tester = nil
    if params[:qa_actor].present?
      tester = @qa_testers.find { |user| user.id.to_s == params[:qa_actor].to_s }
      return render_404 unless tester && (@qa_tester_ids.empty? || @qa_tester_ids.include?(tester.id))
    end
    range = nil
    if params[:qa_bucket].present?
      return render_404 unless @period_start
      interval = TicketJourneyPeriodicReturns.intervals(@period_start, @period_end)
        .find { |_first, last| last.iso8601 == params[:qa_bucket] }
      return render_404 unless interval

      range = interval.first..interval.last
    end
    summary = @qa_summary_source.calculate(actor: tester&.id, range: range)
    role = params[:qa_gate].presence
    queue_metric = %w[queue due_soon].include?(metric)
    if role
      available_roles = queue_metric ? TicketJourneyQaDashboardSummary::ROLES : @qa_available_roles
      return render_404 unless available_roles.include?(role)
      return render_404 if tester && !@qa_roles_by_tester.fetch(tester.id, []).include?(role)

      gate = summary[:workflow][role]
      return render_404 unless gate && gate.key?(metric.to_sym)

      rows = gate.fetch(metric.to_sym)
    else
      return render_404 unless summary[:sets].key?(metric.to_sym)

      rows = summary[:sets].fetch(metric.to_sym)
    end
    queue_group = params[:qa_queue_assignee].presence
    if queue_group
      return render_404 unless metric == 'queue' && !tester && !range

      group_tester = @qa_comparison_testers.find { |user| user.id.to_s == queue_group }
      group_label = TicketJourneyQaDashboardSummary::QUEUE_GROUPS[queue_group] || group_tester&.name
      return render_404 unless group_label

      rows = TicketJourneyQaDashboardSummary.queue_by_assignee(rows, @qa_comparison_testers.map(&:id))
        .fetch(queue_group, [])
    end
    label = @period_start && metric == 'queue' ? 'Test Queue at Report End' : TicketJourneyQaDashboardSummary::METRICS.fetch(metric)
    @qa_detail_title = [label, role, tester&.name, group_label].compact.join(' — ')
    issues = rows.map { |row| row[:issue] }.uniq(&:id).sort_by(&:id)
    @qa_detail_count = issues.size
    @qa_detail_page_count = [(@qa_detail_count / 100.0).ceil, 1].max
    @qa_detail_page = params[:page].to_i.clamp(1, @qa_detail_page_count)
    @qa_detail_issues = issues.slice((@qa_detail_page - 1) * 100, 100)
    @qa_detail_params = @qa_params.merge(qa_detail: metric, qa_gate: role, qa_actor: tester&.id,
      qa_bucket: params[:qa_bucket].presence, qa_queue_assignee: queue_group)
    if queue_metric
      @qa_detail_queue = rows.index_by { |row| row[:issue].id }
      ids = @qa_detail_issues.filter_map { |issue| @qa_detail_queue.fetch(issue.id)[:assignee_id] }
      @qa_detail_assignees = Principal.where(id: ids.uniq).index_by(&:id)
    end
    @qa_detail_range = range
    @qa_detail_pairing = summary[:paired] if metric == 'efficiency'
    render :qa_detail
  end

  def qa_filters
    prepare_ad_hoc_report if @ad_hoc && !@ad_hoc_params
    @date ||= params[:as_of].present? ? Date.iso8601(params[:as_of]) : Date.current
    return if @date > Date.current

    @selected_owner_ids = []
    @qa_params = { tab: 'qa', dashboard_type: @dashboard_type, calculate: '1', as_of: @date.iso8601 }
    @qa_params.merge!(@ad_hoc_params, @ad_hoc_selections.except(:tester_ids)) if @ad_hoc
    tester_ids = Array(params[:tester_ids]).reject(&:blank?)
    return unless tester_ids.all? { |id| id.to_s.match?(/\A[1-9]\d*\z/) }

    @qa_tester_ids = tester_ids.map(&:to_i).uniq
    @qa_params[:tester_ids] = @qa_tester_ids if @qa_tester_ids.any?
    return @date if @dashboard_type == 'live'

    @period_end ||= params[:red].present? ? Date.iso8601(params[:red]) : @date
    @period_start ||= params[:rsd].present? ? Date.iso8601(params[:rsd]) : @period_end.beginning_of_month
    return if @period_start > @period_end || @period_end > Date.current

    @qa_params.merge!(rsd: @period_start.iso8601, red: @period_end.iso8601)
    @period_end
  rescue ArgumentError, TypeError
    nil
  end

  def qa_correction_allowed?(issue)
    qa_review_permission?(issue, :manage_qa_scoring_corrections)
  end

  def qa_reason_assignment_allowed?(issue)
    qa_review_permission?(issue, :manage_return_reason_assignments)
  end

  def qa_review_permission?(issue, permission)
    levels = TicketJourney::PerformanceAccess.granted_levels(User.current, issue.project, 'qa')
    required = [TicketJourney::PerformanceAccess.section_level(performance_access_settings, 'qa', :false_pass_audit),
      TicketJourney::PerformanceAccess.detail_level(performance_access_settings, 'qa', 'shared', 'false_passes')]
    (required - levels).empty? &&
      performance_section_visible?(:false_pass_audit) && performance_detail_visible?('false_passes') &&
      User.current.allowed_to?(permission, @project) &&
      User.current.allowed_to?(permission, issue.project)
  end

  def profile_periodic_time_sql
    phases = %i[time_entries monthly_time_entries custom_fields rework other]
    totals = phases.to_h { |phase| [phase, { count: 0, ms: 0.0 }] }
    request_fiber = Fiber.current
    subscriber = lambda do |_name, start, finish, _id, payload|
      next if Fiber.current != request_fiber || payload[:cached]

      phase = totals.fetch(@periodic_time_sql_phase || :other)
      phase[:count] += 1
      phase[:ms] += (finish - start) * 1_000
    end
    result = ActiveSupport::Notifications.subscribed(subscriber, 'sql.active_record', monotonic: true) { yield }
    metrics = totals.map { |phase, stats| "#{phase}=#{stats[:count]} queries/#{stats[:ms].round(1)} ms" }.join(', ')
    Rails.logger.info("Periodic Time SQL profile (#{request.request_id}): #{metrics}")
    result
  end

  def measure_periodic_time_sql(phase)
    previous_phase = @periodic_time_sql_phase
    @periodic_time_sql_phase = phase
    yield
  ensure
    @periodic_time_sql_phase = previous_phase
  end

  def render_periodic_tickets(requested_owners)
    page = @developer_award ? :developer_award : (@periodic_time ? :periodic_time : (@periodic_returns ? :periodic_returns : :periodic_tickets))
    return render(page) if (requested_owners.empty? && !@metric) || @ad_hoc_invalid
    return render_404 if requested_owners.empty?

    if @periodic_time
      @settings = Setting.plugin_redmine_ticket_journey
      @calendar = TicketJourney::WorkingCalendar.new(@settings)
      @time_owner_hours, @time_hours_fallback = {}, Set.new
      @periodic_project_time_permissions = periodic_time_project_permissions
      allowed = @periodic_project_time_permissions.values
      @periodic_time_available, @periodic_time_any_available = allowed.all?, allowed.any?
      prepare_work_rework(requested_owners, @period_end) unless @metric || @developer_award
      unless @metric || @developer_award
        @monthly_efficiency = TicketJourneyPeriodicTime.efficiency_month_ends(@period_end).to_h do |day|
          owner_totals = requested_owners.to_h do |id|
            [id, { weight: 0.0, hours: 0.0, expected_weight: 0.0, estimated_hours: 0.0 }]
          end
          [day, owner_totals]
        end
      end
      @time_bucket = !@developer_award && params[:time_bucket].present? ? Date.iso8601(params[:time_bucket]) : nil
      return render_404 if @time_bucket && (!@metric || !TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).map(&:last).include?(@time_bucket))
      return render_404 if @metric == 'time_mix' && params[:mix_scope].present? && !%w[personal package archived].include?(params[:mix_scope])
    end

    @trend_date = if @metric&.start_with?('trend_')
      Date.iso8601(params[:trend_date].to_s)
    end
    valid_dates = if @periodic_returns
      TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).map(&:last)
    else
      TicketJourneyPeriodicTickets.trend_dates(@period_start, @period_end)
    end
    if @trend_date && !valid_dates.include?(@trend_date)
      return render_404
    end
    selected = requested_owners.to_set
    statuses = IssueStatus.all.index_by { |status| status.id.to_s }
    scope = performance_tracker_scope(Issue.visible(User.current).where(project_id: performance_project_ids))
      .where('issues.created_on <= ?', @period_end.in_time_zone.end_of_day)
      .select(Issue.column_names.reject { |name| name == 'description' }.map { |name| "issues.#{name}" })
      .preload(:project, :tracker, :priority)
    unfiltered_scope = scope
    scope = apply_ad_hoc_query(scope)
    member_ids = @owners.map { |owner| owner.id.to_s }
    candidate_filter = periodic_candidate_filter_enabled?
    if candidate_filter
      scope = TicketJourneyPerformance.periodic_candidate_scope(scope, requested_owners,
        member_ids: member_ids, user: User.current,
        first_day: @periodic_time ? @period_start : nil,
        last_day: @periodic_time ? @period_end : nil)
    end
    rows = []
    discovered = Set.new
    if @award_v10ha_preview
      @award_age_census = TicketJourney::DeveloperAwardAge::Census.new(first_day: @period_start,
        last_day: @period_end, owner_ids: requested_owners, statuses: statuses,
        complete: v10ha_quality_scope_complete? && !@award_scope_differences.key?('tickets') && !@award_scope_differences.key?('time'))
    end
    scanned = 0
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    Issue.uncached do
      scope.find_in_batches(batch_size: TicketJourneyPerformance::BATCH_SIZE) do |batch|
        scanned += batch.size
        values = measure_periodic_time_sql(:custom_fields) do
          TicketJourneyPerformance.batch_field_values(batch, field_ids: @periodic_returns ? [57, 66, 70] : [57, 70])
        end
        if @award_age_census
          # Historical Pending membership must not be selected by current CF57,
          # status or due date. Keep the normal Periodic selection below intact.
          age_history = TicketJourneyPeriodicTickets.history_for(batch.map(&:id), @period_end)
          batch.each do |issue|
            @award_age_census.add(issue, values.fetch(issue.id), age_history.fetch(issue.id, []))
          end
        end
        if @periodic_time && !@developer_award
          hours = measure_periodic_time_sql(:time_entries) do
            TicketJourneyPeriodicTime.load_hours(batch.map(&:id), @period_start, @period_end, requested_owners)
          end
        end
        selected_batch = batch.select do |issue|
          owner = values.fetch(issue.id).find { |value| value.custom_field.id == 57 }&.value.to_s
          discovered << owner if owner.present?
          booked = @periodic_time && !@developer_award && (hours[:logs].key?(issue.id) || hours[:invalid_logs].keys.any? { |id, _user, _day| id == issue.id })
          if booked
            hours[:logs].fetch(issue.id, {}).each_key { |user| discovered << user }
            hours[:invalid_logs].each_key { |id, user, _day| discovered << user.to_s if id == issue.id }
          end
          selected.include?(owner) || booked
        end
        next if selected_batch.empty?

        # The four award metrics depend on the selected current owners' ticket
        # packages, not personal time booked on someone else's tickets, lifetime
        # ticket cost or activity mix. Keep the exact period owner-hour query
        # and the separate verified lifetime ownership evidence for DTC.
        if @developer_award
          hours = measure_periodic_time_sql(:time_entries) do
            TicketJourneyPeriodicTime.load_hours(selected_batch.map(&:id), @period_start, @period_end, requested_owners, owner_only: true)
          end
        end

        history = if @periodic_returns
          TicketJourneyPeriodicTickets.history_for(selected_batch.map(&:id), @period_end, include_return_reason: true)
        elsif @metric == 'reassigned'
          TicketJourneyPeriodicTickets.history_for(selected_batch.map(&:id), @period_end, include_start_date: true)
        else
          TicketJourneyPeriodicTickets.history_for(selected_batch.map(&:id), @period_end)
        end
        logged_owners = TicketJourneyPeriodicTime.verified_logged_owners(selected_batch, history, @period_end) if @periodic_time
        monthly_hours = nil
        if @monthly_efficiency
          monthly_start = @monthly_efficiency.keys.first.beginning_of_month
          if @period_start <= monthly_start
            monthly_hours = hours
          else
            monthly_issue_ids = selected_batch.select do |issue|
              @periodic_project_time_permissions.fetch(issue.project_id, false) &&
                values.fetch(issue.id).any? { |value| value.custom_field.id == 57 && selected.include?(value.value.to_s) }
            end.map(&:id)
            if monthly_issue_ids.any?
              monthly_hours = measure_periodic_time_sql(:monthly_time_entries) do
                TicketJourneyPeriodicTime.load_hours(monthly_issue_ids,
                  monthly_start, @monthly_efficiency.keys.last, requested_owners, owner_only: true)
              end
            end
          end
        end
        rework_candidates = []
        selected_batch.each do |issue|
          owner_value = values.fetch(issue.id).find { |value| value.custom_field.id == 57 }
          owner = owner_value&.value.to_s
          row = TicketJourneyPeriodicTickets.row(issue, @period_start, @period_end, statuses,
            history.fetch(issue.id, []), values.fetch(issue.id), owner)
          if @periodic_time && row
            row = TicketJourneyPeriodicTime.enrich(row, issue, hours,
              @periodic_project_time_permissions.fetch(issue.project_id, false), !owner_value.nil?)
            row[:ticket_hours] = nil if @developer_award # Lifetime cost is intentionally not loaded.
            if selected.include?(owner)
              journals = history.fetch(issue.id, [])
              row.merge!(TicketJourneyPeriodicTime.completion_history(row, journals, statuses, @period_end,
                logged_owner_ids: logged_owners[issue.id]))
              row[:planning_history] = journals if @metric == 'reassigned' && row[:reassignments].any?
            end
            if monthly_hours && selected.include?(owner) && row[:time_allowed] && row[:estimate] && !row[:missing_weight]
              month_row = monthly_hours.equal?(hours) ? row : TicketJourneyPeriodicTime.enrich(row, issue, monthly_hours, true, true)
              add_monthly_efficiency(issue, month_row, statuses, history.fetch(issue.id, []), values.fetch(issue.id))
            end
            if @work_rework && selected.include?(owner) && row[:current_done]
              monthly = @work_rework_months.fetch(owner, {}).keys.filter_map do |day|
                snapshot = TicketJourneyPerformance.snapshot(issue, day, statuses, history: history[issue.id],
                  visible_values: values.fetch(issue.id), owner_value: owner)
                [day, snapshot] if snapshot && TicketJourneyPeriodicTickets.delivered?(snapshot, day.beginning_of_month, day)
              end
              delivered = TicketJourneyPeriodicTickets.delivered?(row, @period_start, @period_end)
              rework_candidates << [issue, row, delivered, monthly] if delivered || monthly.any?
            end
          end
          if @periodic_returns && row && TicketJourneyPeriodicTickets.delivered?(row, @period_start, @period_end) &&
              !TicketJourneyPeriodicTickets.excluded?(row)
            row = TicketJourneyPeriodicReturns.enrich(row, issue, history.fetch(issue.id, []), statuses, @period_end, values.fetch(issue.id))
            if @award_v10ha_preview && row[:return_count].positive?
              row[:gate_streaks] = TicketJourney::DeveloperAwardStreak.for_issue(issue, history.fetch(issue.id, []), statuses, @period_end)
            end
          end
          rows << row if row
        end
        if rework_candidates.any?
          measure_periodic_time_sql(:rework) do
            ids = rework_candidates.map { |issue, _row, _delivered, _monthly| issue.id }
            lifetime_hours = TicketJourneyPerformanceTime.hours_for(ids, @period_end, by_activity: true)
            lifetime_owner_hours = TicketJourneyPerformanceTime.owner_hours_for(ids, requested_owners, @period_end, by_day: true)
            rework_candidates.each do |issue, row, delivered, monthly|
              owner = row[:owner_id]
              entries = TicketJourneyWorkRework.classify(issue, history[issue.id], statuses, @period_end, lifetime_hours[issue.id])
              booked = lifetime_owner_hours.fetch([issue.id, owner.to_i], [])
              allowed = @periodic_project_time_permissions.fetch(issue.project_id, false)
              if delivered
                TicketJourneyWorkRework.add!(@work_rework.fetch(owner), row, entries, booked, @period_end, allowed,
                  period_start: @period_start)
              end
              monthly.each do |day, snapshot|
                TicketJourneyWorkRework.add!(@work_rework_months.fetch(owner).fetch(day), snapshot, entries, booked, day, allowed)
              end
            end
          end
        end
      end
    end
    scan_label = @developer_award ? 'Developer of the Month' : "Periodic #{@performance_tab.titleize}"
    Rails.logger.info("#{scan_label} scan: #{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(3)}s " \
      "(mode=#{candidate_filter ? 'candidate' : 'full'}, scanned=#{scanned}, rows=#{rows.size})")
    if @ad_hoc
      missing = requested_owners - member_ids - discovered.to_a
      discovered.merge(discover_owner_ids(candidate_issues(unfiltered_scope, missing))) if missing.any?
    end
    discovered.merge(@award_age_census.historical_owners) if @award_age_census
    return render_404 unless requested_owners.all? { |id| discovered.include?(id) || member_ids.include?(id) }

    @owners = alphabetical_owners(User.active.where(id: (member_ids + discovered.to_a).uniq))
    @selected_owners = alphabetical_owners(User.where(id: requested_owners))
    return render_404 unless @selected_owners.size == requested_owners.size

    @selected_owner_ids = @selected_owners.map { |owner| owner.id.to_s }
    @owner_label = @selected_owners.map(&:name).join(', ')
    if !@ad_hoc && !@developer_award && ENV['REDMINE_PERIODIC_SCAN_AUDIT'] == '1'
      payload = [rows, @owners.map(&:id), @selected_owner_ids]
      payload.concat([@monthly_efficiency, @work_rework, @work_rework_months, @periodic_project_time_permissions]) if @periodic_time
      digest = Digest::SHA256.hexdigest(ActiveSupport::JSON.encode(periodic_audit_value(payload)))
      Rails.logger.info("#{scan_label} parity: mode=#{candidate_filter ? 'candidate' : 'full'} rows=#{rows.size} sha256=#{digest}")
    end
    return render_developer_award(rows) if @developer_award
    return render_periodic_time(rows) if @periodic_time
    @periodic_report = TicketJourneyPeriodicTickets.calculate(rows, @period_start, @period_end,
      with_trends: !@periodic_returns, include_all_statuses: @ad_hoc_tickets, deadline_reporting: !@ad_hoc && !@periodic_returns)
    return render_periodic_returns(rows) if @periodic_returns
    unless @metric
      @periodic_owners = @selected_owners.map do |owner|
        owner_rows = rows.select { |row| row[:owner_id] == owner.id.to_s }
        { owner: owner, report: TicketJourneyPeriodicTickets.calculate(owner_rows, @period_start, @period_end,
          include_all_statuses: @ad_hoc_tickets) }
      end
      return render :periodic_tickets
    end
    @detail_title = TicketJourneyPeriodicTickets::LABELS.fetch(@metric)
    records = if @trend_date
      TicketJourneyPeriodicTickets.trend_rows(@periodic_report[:sets], @metric.delete_prefix('trend_'), @trend_date)
    else
      @periodic_report[:sets].fetch(@metric)
    end
    @sort, @direction = TicketJourneyPerformance.detail_sort_options(@metric, params[:sort], params[:direction])
    @group_by = TicketJourneyPerformance::DETAIL_GROUPS.key?(params[:group_by]) ? params[:group_by] : nil
    names = @selected_owners.to_h { |owner| [owner.id.to_s, owner.name] }
    records = records.map { |row| row.merge(owner_name: names[row[:owner_id]]) }
    @detail_rows = TicketJourneyPerformance.sort_details(records, @sort, @direction, group_by: @group_by)
    @matching_issue_ids = @detail_rows.map { |row| row[:id] }
    @detail_count = @detail_rows.size
    @detail_weight = TicketJourneyPerformance.weight(@detail_rows)
    @group_totals = @detail_rows.group_by { |row| TicketJourneyPerformance.detail_group_key(row, @group_by) }
      .transform_values { |group| TicketJourneyPeriodicTickets.summary(group) }
    @page_count = [(@detail_count / 100.0).ceil, 1].max
    @page = [[params[:page].to_i, 1].max, @page_count].min
    @detail_rows = @detail_rows.slice((@page - 1) * 100, 100) || []
    @detail_issues = Issue.visible(User.current).where(project_id: performance_project_ids, id: @detail_rows.map { |row| row[:id] })
      .includes(:project, :tracker, :priority).index_by(&:id)
    @detail_rows.select! { |row| @detail_issues.key?(row[:id]) }
    render :periodic_details
  end

  # Enabled by default, with an emergency full-scan switch. Ad-Hoc and the
  # separate confidential award keep their established scans.
  def periodic_candidate_filter_enabled?
    !@ad_hoc && !@developer_award && ENV.fetch('REDMINE_PERIODIC_CANDIDATE_FILTER', '1') == '1' &&
      TicketJourneyPerformance.native_issue_field_reader?
  end

  def live_candidate_filter_enabled?
    !@ad_hoc && ENV.fetch('REDMINE_LIVE_CANDIDATE_FILTER', '1') == '1' &&
      TicketJourneyPerformance.native_issue_field_reader?
  end

  # Audit only: stabilize unordered hash keys (including array/date keys), but
  # retain row/entry order and values. Never log the payload itself.
  def periodic_audit_value(value)
    case value
    when Hash
      value.sort_by { |key, _| ActiveSupport::JSON.encode(key) }.map do |key, entry|
        [periodic_audit_value(key), periodic_audit_value(entry)]
      end
    when Array
      value.map { |entry| periodic_audit_value(entry) }
    when Set
      value.map { |entry| periodic_audit_value(entry) }.sort_by { |entry| ActiveSupport::JSON.encode(entry) }
    when Struct
      periodic_audit_value(value.to_h)
    else
      value
    end
  end

  def prepare_work_rework(owner_ids, date)
    @work_rework = owner_ids.to_h { |id| [id, TicketJourneyWorkRework.summary.merge(review: [])] }
    @work_rework_months = {}
    return unless owner_ids.size > 1

    dates = TicketJourneyPerformance.completed_month_ends(date)
    @work_rework_months = owner_ids.to_h do |id|
      [id, dates.to_h { |day| [day, TicketJourneyWorkRework.summary] }]
    end
  end

  def add_monthly_efficiency(issue, row, statuses, history, values)
    owner_id = row[:owner_id]
    @monthly_efficiency.each do |last, owners|
      next if row[:created_date] > last

      first = last.beginning_of_month
      hours = TicketJourneyPeriodicTime.personal_hours(row, owner_id, first, last)
      next unless TicketJourneyPeriodicTime.efficiency_pair?(row, hours)

      snapshot = TicketJourneyPeriodicTickets.row(issue, first, last, statuses, history, values, owner_id)
      next unless snapshot && !TicketJourneyPeriodicTickets.excluded?(snapshot) &&
        TicketJourneyPeriodicTickets.category(snapshot, first, last)

      totals = owners.fetch(owner_id)
      totals[:hours] += hours
      totals[:expected_weight] += snapshot[:weight]
      totals[:estimated_hours] += row[:estimate]
      totals[:weight] += snapshot[:weight] if TicketJourneyPeriodicTickets.delivered?(snapshot, first, last)
    end
  end

  def render_periodic_time(rows)
    build = lambda do |first, last, packages = nil|
      @selected_owners.map do |owner|
        id = owner.id.to_s
        report = TicketJourneyPeriodicTime.owner_report(rows, id, first, last, @calendar, @settings, time_daily_hours(id),
          total_available: @periodic_time_available, any_time_available: @periodic_time_any_available,
          package: packages && packages[id], completion_range: packages ? [first, last] : nil,
          comparison_range: [@period_start, @period_end])
        { owner: owner, report: report }
      end
    end
    @periodic_time_owners = build.call(@period_start, @period_end)
    @periodic_time_report = TicketJourneyPeriodicTime.aggregate(@periodic_time_owners.map { |entry| entry[:report] }, @settings)
    @periodic_time_completion = %w[expected completed other debt].to_h do |key|
      summaries = @periodic_time_owners.map { |entry| entry[:report][:tickets][:summaries][key] }
      [key, { count: summaries.sum { |summary| summary[:count] }, weight: summaries.sum { |summary| summary[:weight] } }]
    end
    packages = @periodic_time_owners.to_h { |entry| [entry[:owner].id.to_s, entry[:report][:tickets]] }
    @estimate_allowance = TicketJourney::PerformanceSettings.time_threshold(@settings, 'performance_estimate_allowance')
    if !@metric || @metric == 'time_mix'
      development_ids = TicketJourney::PerformanceSettings.development_activities.pluck(:id).map(&:to_s)
      @time_mix = TicketJourneyPeriodicTimeMix.calculate(rows, @periodic_time_owners, @period_start, @period_end, development_ids, available: @periodic_time_available)
      records = @time_mix[:personal] + @time_mix[:package] + @time_mix[:archived]
      @time_mix_users = User.where(id: records.map { |entry| entry[:user_id] }.uniq).to_h { |user| [user.id.to_s, user.name] }
      @time_mix_activities = TimeEntryActivity.where(id: records.map { |entry| entry[:activity_id] }.uniq).to_h { |activity| [activity.id.to_s, activity.name] }
      return render_periodic_time_mix if @metric == 'time_mix'
    end
    if @metric
      entries = @periodic_time_owners
      @time_detail_start, @time_detail_end = @period_start, @period_end
      if @time_bucket
        first, last = TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).find { |_start, finish| finish == @time_bucket }
        @time_detail_start, @time_detail_end = first, last
        entries = build.call(first, last, packages)
      end
      @detail_title = TicketJourneyPeriodicTime::LABELS.fetch(@metric)
      records = entries.flat_map do |entry|
        entry[:report][:sets].fetch(@metric).map { |row| row.merge(report_owner_id: entry[:owner].id.to_s, report_owner_name: entry[:owner].name) }
      end
      @time_sort = %w[id actor].include?(params[:sort]) ? params[:sort] : 'id'
      @direction = params[:direction] == 'desc' ? 'desc' : 'asc'
      @time_group = TicketJourneyPeriodicTime::GROUP_FIELDS.key?(params[:time_group]) ? params[:time_group] : nil
      records.sort! do |left, right|
        group = TicketJourneyPeriodicTime.group_value(left, @time_group).downcase <=> TicketJourneyPeriodicTime.group_value(right, @time_group).downcase
        next group unless group.zero?
        a = @time_sort == 'actor' ? [left[:report_owner_name].downcase, left[:id]] : [left[:id], left[:report_owner_id].to_i]
        b = @time_sort == 'actor' ? [right[:report_owner_name].downcase, right[:id]] : [right[:id], right[:report_owner_id].to_i]
        (a <=> b) * (@direction == 'desc' ? -1 : 1)
      end
      @time_group_totals = records.group_by { |row| TicketJourneyPeriodicTime.group_value(row, @time_group) }.transform_values(&:size)
      @detail_count = records.size
      @matching_issue_ids = records.map { |row| row[:id] }.uniq
      @page_count = [(@detail_count / 100.0).ceil, 1].max
      @page = [[params[:page].to_i, 1].max, @page_count].min
      @detail_rows = records.slice((@page - 1) * 100, 100) || []
      @detail_issues = Issue.visible(User.current).where(project_id: performance_project_ids, id: @detail_rows.map { |row| row[:id] }).includes(:project, :tracker).index_by(&:id)
      @detail_rows.select! { |row| @detail_issues.key?(row[:id]) }
      owner_ids = @detail_rows.select { |row| row[:owner_visible] }.map { |row| row[:owner_id] }.reject(&:blank?).uniq
      @current_owner_names = User.where(id: owner_ids).to_h { |user| [user.id.to_s, user.name] }
      prepare_periodic_reassignment_details if @metric == 'reassigned'
      return render :periodic_time_details
    end
    @periodic_time_trends = TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).map do |first, last|
      entries = build.call(first, last, packages)
      { start: first, date: last, owners: entries, report: TicketJourneyPeriodicTime.aggregate(entries.map { |entry| entry[:report] }, @settings) }
    end
    render :periodic_time
  end

  def prepare_periodic_reassignment_details
    histories = @detail_rows.flat_map { |row| row.fetch(:planning_history, []) }
    journals = Journal.where(id: histories.map(&:id)).index_by(&:id)
    @detail_rows.each do |row|
      issue = @detail_issues.fetch(row[:id])
      visible_history = row.fetch(:planning_history, []).select do |entry|
        journal = journals[entry.id]
        journal && (!journal.private_notes? || journal.user_id == User.current.id ||
          User.current.allowed_to?(:view_private_notes, issue.project))
      end
      visible_ids = visible_history.map(&:id).to_set
      row[:visible_reassignments] = row[:reassignments].select { |change| visible_ids.include?(change[:journal_id]) }
      row[:schedule_changes] = visible_history.flat_map do |entry|
        day = entry.created_on.in_time_zone.to_date
        next [] if day > @period_end

        entry.details.filter_map do |detail|
          next unless detail.property == 'attr' && %w[start_date due_date].include?(detail.prop_key) && detail.old_value.to_s != detail.value.to_s

          { day: day, field: detail.prop_key.humanize, before: detail.old_value, after: detail.value }
        end
      end
    end
    change_owner_ids = @detail_rows.flat_map do |row|
      row[:visible_reassignments].flat_map { |change| change.values_at(:old_id, :new_id) }
    end.reject(&:blank?).uniq
    @change_owner_names = User.where(id: change_owner_ids).to_h { |user| [user.id.to_s, user.name] }
  end

  def render_periodic_time_mix
    @mix_scope = params[:mix_scope].presence || 'personal'
    return render_404 unless %w[personal package archived].include?(@mix_scope)
    @mix_filters = params.permit(:mix_scope, :mix_activity, :mix_user, :mix_category, :mix_tracker, :mix_owner).to_h.symbolize_keys
    records = @time_mix.fetch(@mix_scope.to_sym)
    @time_detail_start, @time_detail_end = @period_start, @period_end
    if @time_bucket
      @time_detail_start, @time_detail_end = TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).find { |_first, last| last == @time_bucket }
      records = records.select { |entry| entry[:day].between?(@time_detail_start, @time_detail_end) }
    end
    { mix_activity: :activity_id, mix_user: :user_id, mix_category: :category, mix_tracker: :tracker, mix_owner: :package_owner }.each do |param, field|
      records = records.select { |entry| entry[field] == params[param] } if params[param].present?
    end
    @mix_sort = %w[day user activity ticket].include?(params[:mix_sort]) ? params[:mix_sort] : 'day'
    @mix_direction = params[:direction] == 'desc' ? 'desc' : 'asc'
    @mix_group = { 'tracker' => :tracker, 'category' => :category, 'user' => :user_id, 'activity' => :activity_id }[params[:mix_group]]
    records = records.sort_by do |entry|
      primary = case @mix_sort
      when 'user' then @time_mix_users[entry[:user_id]].to_s.downcase
      when 'activity' then @time_mix_activities[entry[:activity_id]].to_s.downcase
      when 'ticket' then entry[:issue_id]
      else entry[:day]
      end
      [@mix_group ? entry[@mix_group].to_s : '', primary, entry[:issue_id], entry[:user_id], entry[:activity_id], entry[:day]]
    end
    records.reverse! if @mix_direction == 'desc'
    @mix_group_counts = records.group_by { |entry| entry[@mix_group] }.transform_values(&:size)
    @mix_summary = TicketJourneyPeriodicTimeMix.summarize(records, @time_mix[:development_ids], available: @time_mix[:available])
    @matching_issue_ids = records.map { |entry| entry[:issue_id] }.uniq
    @detail_count = records.size
    @page_count = [(@detail_count / 100.0).ceil, 1].max
    @page = [[params[:page].to_i, 1].max, @page_count].min
    @mix_detail_rows = records.slice((@page - 1) * 100, 100) || []
    @detail_issues = Issue.visible(User.current).where(project_id: performance_project_ids, id: @mix_detail_rows.map { |entry| entry[:issue_id] }).index_by(&:id)
    @mix_detail_rows.select! { |entry| @detail_issues.key?(entry[:issue_id]) }
    render :periodic_time_mix_details
  end

  def periodic_time_project_permissions
    Project.where(id: performance_project_ids).to_h { |project| [project.id, User.current.allowed_to?(:view_time_entries, project)] }
  end

  def render_developer_award(rows)
    @award_retrieved_at = Time.current
    # Only expose history for currently visible, scoped ticket rows and the
    # explicit roster/month. No decisions from another report root are reused.
    history = @award_v10ha_preview ? {} : TicketJourneyAwardDecision.where(project_id: @project.id, month: @period_start,
      owner_id: @selected_owners.map(&:id), issue_id: rows.map { |row| row[:id] }.uniq).order(:id).to_a.group_by(&:owner_id)
    quality_complete = @award_v10ha_preview && v10ha_quality_scope_complete?
    if @award_v10ha_preview
      setup_v10ha_baselines(quality_complete)
      return save_v10ha_baseline if @award_baseline_request
      @award_can_manage = quality_complete && @award_scope_differences.empty? && User.current.allowed_to?(:manage_developer_award_v10ha_reviews, @project)
      history = quality_complete && @award_scope_differences.empty? ? TicketJourneyAwardV10haReview.where(project_id: @project.id, month: @period_start,
        scope_digest: @award_baseline_scope_digest, owner_id: @selected_owners.map(&:id), issue_id: rows.map { |row| row[:id] }.uniq).order(:id).to_a.group_by(&:owner_id) : {}
    end
    @award_entries = @selected_owners.map do |owner|
      id = owner.id.to_s
      time = TicketJourneyPeriodicTime.owner_report(rows, id, @period_start, @period_end, @calendar, @settings,
        time_daily_hours(id), total_available: @periodic_time_available, any_time_available: @periodic_time_any_available,
        comparison_range: [@period_start, @period_end])
      returns = TicketJourneyPeriodicReturns.calculate(time[:tickets], @period_start, @period_end)[:expected]
      entry = if @award_v10ha_preview
        TicketJourney::DeveloperAwardReview.build_v10ha_preview(time, returns, owner_id: id, first_day: @period_start,
          last_day: @period_end, scope_differences: @award_scope_differences, time_available: @periodic_time_available,
          quality_complete: quality_complete, net_age: @award_age_census.report(id, time),
          baseline: @award_baselines.fetch(owner.id, []).last, history: history.fetch(owner.id, []),
          efficiency_coverage: v10ha_efficiency_coverage(time, id))
      else
        TicketJourney::DeveloperAwardReview.build(time, returns, owner_id: id, first_day: @period_start,
          last_day: @period_end, config: @award_config, history: history.fetch(owner.id, []),
          scope_differences: @award_scope_differences, time_available: @periodic_time_available)
      end
      entry.merge(owner: owner)
    end
    return save_v10ha_review if @award_v10ha_review_request
    return save_developer_award_decision if @award_decision_request
    @award_entries = TicketJourney::DeveloperAward.rank(@award_entries)
    @award_leader = TicketJourney::DeveloperAward.leader(@award_entries)
    if @award_v10ha_preview
      if @award_scope_differences.any?
        @award_leader = { message: 'V10HA preview: selection pending until source scopes are reconciled.' }
      elsif @award_entries.any? { |entry| entry[:eligibility] != 'Ineligible' && entry[:pending_qa].any? }
        @award_leader = { message: 'V10HA preview: selection pending until material QA reviews are resolved.' }
      else
        @award_leader[:message] = "V10HA acceptance preview. #{@award_leader[:message]} No official approved result."
      end
    elsif @award_scope_differences.any?
      @award_leader = { message: 'Selection pending: award and source-report project scopes must be reconciled.' }
    elsif @award_entries.any? { |entry| entry[:pending_escalation] }
      @award_leader = { message: 'Selection pending: resolve outstanding award QA escalations.' }
    end
    return render_developer_award_csv if request.format.csv?
    render :developer_award
  end

  def v10ha_baseline_setter?
    User.current.allowed_to?(:manage_developer_award_v10ha_baselines, @project) &&
      TicketJourney::DeveloperAward.v10ha_baseline_setters(performance_access_settings).include?(User.current.id)
  end

  def setup_v10ha_baselines(quality_complete)
    @award_baseline_scope = ActiveSupport::JSON.encode({ project_ids: @award_project_ids.sort,
      trackers: TicketJourneyPerformance::TRACKERS.sort })
    @award_baseline_scope_digest = Digest::SHA256.hexdigest(@award_baseline_scope)
    # Baseline quantities are confidential, and must not be used to score a
    # partial cohort. Never disclose a baseline from a different scope.
    full_scope = quality_complete && @award_scope_differences.empty?
    @award_baseline_can_set = full_scope && v10ha_baseline_setter?
    @award_baselines = if full_scope
      TicketJourneyAwardBaseline.scoped(@project.id, @period_start, @award_baseline_scope_digest)
        .where(owner_id: @selected_owners.map(&:id)).order(:id).to_a.group_by(&:owner_id)
    else
      {}
    end
  end

  def save_v10ha_baseline
    return render_403 unless @award_baseline_can_set
    return render_error(message: 'Report scope changed. Reload before recording a baseline.', status: 422) unless params[:scope_digest] == @award_baseline_scope_digest
    owner = @selected_owners.find { |candidate| candidate.id.to_s == params[:baseline_owner_id] }
    return render_404 unless owner
    amount = params[:expected_cw]
    return render_error(message: 'Enter a positive expected CW with up to six decimal places.', status: 422) unless
      amount.is_a?(String) && amount.match?(/\A\d{1,14}(?:\.\d{1,6})?\z/) && BigDecimal(amount).positive?
    return render_404 unless params[:effective_on].is_a?(String) && params[:source].is_a?(String) && params[:reason].is_a?(String)
    effective_on = Date.iso8601(params[:effective_on])
    @project.with_lock do
      records = TicketJourneyAwardBaseline.scoped(@project.id, @period_start, @award_baseline_scope_digest).where(owner_id: owner.id)
      prior = records.order(:id).last
      if prior&.id.to_s != params[:previous_baseline_id].to_s
        flash[:error] = 'The baseline has changed since the page was opened. Reload before recording another revision.'
      else
        record = records.build(project_id: @project.id, month: @period_start, owner_id: owner.id,
          user_id: User.current.id, policy: 'V10HA', scope: @award_baseline_scope, scope_digest: @award_baseline_scope_digest,
          expected_cw: amount, effective_on: effective_on, source: params[:source].strip, reason: params[:reason].strip,
          supersedes_id: prior&.id)
        if record.save
          flash[:notice] = 'Versioned baseline recorded.'
        else
          flash[:error] = record.errors.full_messages.to_sentence
        end
      end
    end
    redirect_to performance_developer_award_path(@project, month: @award_month, policy: 'V10HA',
      owner_ids: @selected_owner_ids, anchor: "award-owner-#{owner.id}"), status: :see_other
  end

  def save_v10ha_review
    return render_403 unless @award_can_manage
    return render_error(message: 'Report scope changed. Reload before recording a review.', status: 422) unless params[:scope_digest] == @award_baseline_scope_digest
    entry = @award_entries.find { |candidate| candidate[:owner].id.to_s == params[:decision_owner_id] }
    item = entry && entry[:review_items].find { |problem| problem[:criterion] == 'quality' && problem[:issue_id].to_s == params[:issue_id] }
    return render_404 unless item
    return render_403 unless item[:actionable]
    return render_error(message: 'Review evidence changed. Reload before recording a decision.', status: 422) unless item[:evidence_digest] == params[:evidence_digest]
    return render_404 unless %w[accept reopen].include?(params[:decision]) && params[:reason].is_a?(String)
    @project.with_lock do
      records = TicketJourneyAwardV10haReview.where(project_id: @project.id, month: @period_start, scope_digest: @award_baseline_scope_digest,
        owner_id: entry[:owner].id, issue_id: item[:issue_id])
      prior = records.order(:id).last
      if prior&.id.to_s != params[:previous_decision_id].to_s
        flash[:error] = 'Review decision changed. Reload before saving.'
      else
        record = records.build(user_id: User.current.id, criterion: 'quality', decision: params[:decision], reason: params[:reason].strip,
          evidence_digest: item[:evidence_digest], supersedes_id: prior&.id)
        if record.save
          flash[:notice] = 'QA review saved; original Quality and eligibility gate are unchanged.'
        else
          flash[:error] = record.errors.full_messages.to_sentence
        end
      end
    end
    redirect_to performance_developer_award_path(@project, month: @award_month, policy: 'V10HA', owner_ids: @selected_owner_ids,
      anchor: "award-review-#{entry[:owner].id}"), status: :see_other
  end

  # Compare the *actual* candidate population, not just role configuration.
  # This query returns only project-level coverage flags. It never loads,
  # scores, exposes, or traverses journals of inaccessible issues.
  def v10ha_project_coverage
    @award_project_coverage ||= begin
      field = IssueCustomField.find_by(id: 57)
      candidates = performance_tracker_scope(Issue.where(project_id: @award_project_ids))
        .where('issues.created_on <= ?', @period_end.in_time_zone.end_of_day)
      visible_ids = Issue.visible(User.current).where(project_id: @award_project_ids).reselect('issues.id').unscope(:order)
      incomplete_projects = candidates.where.not(id: visible_ids).distinct.pluck('issues.project_id').to_set
      Project.where(id: @award_project_ids).order(:name, :id).map do |project|
        reasons = []
        reasons << 'Complete issue visibility not verified' if !User.current.allowed_to?(:view_issues, project) || incomplete_projects.include?(project.id)
        reasons << 'Ticket Owner field (CF57) not visible or unavailable' unless field && field.visible_by?(project, User.current)
        { project_id: project.id, name: project.name, reasons: reasons }
      end
    end
  end

  # Do not certify zero four-return tickets when coverage is incomplete.
  # A visible project may contain candidate-specific field availability gaps.
  def v10ha_quality_scope_complete?
    @award_coverage_diagnostics = v10ha_project_coverage.map do |project|
      reasons = project[:reasons].dup
      if @award_age_census&.hidden_field_project_ids&.include?(project[:project_id])
        reasons << 'Ticket Owner field unavailable on scoped visible candidates'
      end
      project.merge(reasons: reasons)
    end
    !@award_scope_differences.key?('returns') && @award_coverage_diagnostics.size == @award_project_ids.size &&
      @award_coverage_diagnostics.all? { |project| project[:reasons].empty? }
  end

  # The stock Periodic rate uses visible owner hours on its paired expected
  # tickets, including unfinished work. Verify the exact same owner, issue IDs
  # and spent_on range without reading any restricted entry IDs, hours or counts.
  # Do not mistake a visible subtotal (or zero visible entries) for full effort.
  def v10ha_efficiency_coverage(time, owner_id)
    unless @periodic_time_available
      return { status: 'Incomplete', reason: 'Time entry access is not verified across the required projects.' }
    end
    if %w[tickets time].any? { |tab| @award_scope_differences.key?(tab) } ||
        @award_coverage_diagnostics.any? { |project| project[:reasons].any? }
      return { status: 'Incomplete', reason: 'Expected-work issue or Ticket Owner coverage is incomplete; Efficiency cannot be verified.' }
    end
    ids = time[:metrics].fetch('efficiency').fetch(:rows).map { |row| row[:id] }.uniq
    return { status: 'Not applicable', reason: 'No paired expected-work tickets to verify.' } if ids.empty?

    filters = { issue_id: ids, user_id: owner_id, spent_on: @period_start..@period_end }
    visible_ids = TimeEntry.visible(User.current).where(filters).reselect('time_entries.id').unscope(:order)
    if TimeEntry.where(filters).where.not(id: visible_ids).exists?
      { status: 'Incomplete', reason: 'Complete time-entry visibility is not verified for the Efficiency contributor set. Ask an authorized administrator to review access.' }
    else
      { status: 'Verified', reason: nil }
    end
  end

  def save_developer_award_decision
    return render_403 unless @award_can_manage
    entry = @award_entries.find { |candidate| candidate[:owner].id.to_s == params[:decision_owner_id] }
    item = entry && entry[:review_items].find { |problem| problem[:criterion] == params[:criterion] && problem[:issue_id].to_s == params[:issue_id] }
    return render_404 unless item
    return render_403 unless item[:actionable]
    action = params[:decision]
    return render_404 unless %w[exclude accept reopen].include?(action)
    return render_404 if action == 'accept' && item[:criterion] != 'quality'
    return render_404 unless params[:reason].is_a?(String)

    # Validate against freshly calculated problems, then serialize decision
    # writes and reject stale forms. No underlying issue or journal is updated.
    @project.with_lock do
      records = TicketJourneyAwardDecision.where(project_id: @project.id, month: @period_start,
        owner_id: entry[:owner].id, issue_id: item[:issue_id], criterion: item[:criterion])
      latest = records.order(:id).last
      if latest&.id.to_s != params[:previous_decision_id].to_s
        flash[:error] = 'This review changed since the page was opened. Review the latest decision before making another change.'
      elsif latest&.decision == action || (action == 'reopen' && !%w[exclude accept].include?(latest&.decision))
        flash[:warning] = 'This item already has that review status.'
      else
        record = records.build(user_id: User.current.id, decision: action, reason: params[:reason].strip)
        if record.save
          flash[:notice] = 'Award review decision saved. Scores have been recalculated.'
        else
          flash[:error] = record.errors.full_messages.to_sentence
        end
      end
    end
    redirect_to performance_developer_award_path(@project, month: @award_month, owner_ids: @selected_owner_ids,
      anchor: "award-review-#{entry[:owner].id}"), status: :see_other
  end

  def render_developer_award_csv
    require 'csv'
    headings = %w[Month RetrievedAt ProjectIDs OwnerID Developer Rank Eligibility Score ExpectedCW CompletedCW FirstPass EligibleDelivered EfficiencyCW OwnerHours LastOwnerDTCCount]
    headings += TicketJourney::DeveloperAward::CRITERIA.keys.flat_map { |key| %w[actual target limit weight normalized points check reason].map { |field| "#{key}_#{field}" } }
    headings += %w[MinimumTickets MinimumScore ExpectedIDs CompletedIDs FirstPassIDs EfficiencyIDs DTCIDs QAFlagIDs QAEscalationIDs Status]
    headings += %w[PeriodicTicketsProjectIDs PeriodicReturnsProjectIDs PeriodicTimeProjectIDs ScopeStatus]
    headings += %w[RawScore RawEligibility RawExpectedCW RawCompletedCW RawFirstPass RawEligibleDelivered RawExpectedIDs RawCompletedIDs RawQualityIDs]
    headings += TicketJourney::DeveloperAward::CRITERIA.keys.flat_map { |key| %w[actual points check reason].map { |field| "raw_#{key}_#{field}" } }
    headings += %w[AdjustedQualityIDs DeliveryExcludedIDs QualityExcludedIDs EfficiencyExcludedIDs AgeExcludedIDs PendingQAIDs ReviewItems DecisionHistory Policy QualityReturnGate QualityFourReturnCount QualityFourReturnIDs QualityReturnCoverage NetAgeEligible NetAgeCompleted NetAgePending NetAgeOnHoldExcluded NetAgeMeasured NetAgeUnresolved NetAgeGrossDays NetAgeHoldDays NetAgeNetDays NetAgeMeasuredMeanExact NetAgeCoverage NetAgeSourceMatched NetAgeHiddenFields NetAgeLedgerJSON SameGateStreakJSON ScoringExpectedCW BaselineID BaselineSetterID BaselineEffectiveOn BaselineRecordedAt BaselineSource BaselineReason BaselineScope BaselineSupersedesID]
    headings += %w[ProjectCoverageJSON QualityMissingContributorIDs QualityUnexpectedContributorIDs QualityInvalidEvidenceIDs EfficiencyTimeCoverage EfficiencyTimeCoverageReason]
    csv = CSV.generate do |out|
      out << headings
      @award_entries.each do |entry|
        # Prevent spreadsheet formula execution from user-controlled names.
        name = entry[:owner].name.to_s
        name = "'#{name}" if name.match?(/\A[\s]*[=+\-@]|\A[\t\r\n]/)
        values = [@award_month, @award_retrieved_at.iso8601, @award_project_ids.join(' '), entry[:owner].id, name, entry[:rank], entry[:eligibility], entry[:total], entry[:expected][:weight], entry[:completed][:weight], entry[:returns][:sets]['returns_0'].size, entry[:returns][:population], entry[:efficiency][:delivered_weight], entry[:efficiency][:actual_effort], entry[:age][:rows].size]
        values += entry[:criteria].values.flat_map { |item| item.values_at(:actual, :target, :limit, :weight, :normalized, :points, :check, :reason) }
        values += [@award_config['award_minimum_tickets'], @award_config['award_minimum_score'], entry[:evidence]['delivery'].map { |row| row[:id] }.join(' '), entry[:completed_ids].join(' '), entry[:first_pass_ids].join(' '), entry[:evidence]['efficiency'].map { |row| row[:id] }.join(' '), entry[:evidence]['age'].map { |row| row[:id] }.join(' '), entry[:flags].map { |row| row[:id] }.join(' '), entry[:escalated].map { |row| row[:id] }.join(' '), @award_v10ha_preview ? 'V10HA acceptance preview - no official result' : 'Provisional - reconstructed baseline, award-only decisions']
        values += %w[tickets returns time].map { |tab| @developer_award_source_ids.fetch(tab).join(' ') }
        values << (@award_scope_differences.empty? ? 'Matched' : 'Pending - source project scopes differ')
        raw = entry[:raw]
        values += [raw[:total], raw[:eligibility], raw[:expected][:weight], raw[:completed][:weight], raw[:returns][:sets]['returns_0'].size,
          raw[:returns][:population], raw[:evidence]['delivery'].map { |row| row[:id] }.join(' '), raw[:completed_ids].join(' '), raw[:evidence]['quality'].map { |row| row[:id] }.join(' ')]
        values += raw[:criteria].values.flat_map { |item| item.values_at(:actual, :points, :check, :reason) }
        values << entry[:evidence]['quality'].map { |row| row[:id] }.join(' ')
        values += TicketJourney::DeveloperAward::CRITERIA.keys.map { |key| Array(entry[:exclusions][key]).map { |item| item[:issue_id] }.join(' ') }
        values << entry[:pending_qa].map { |item| item[:issue_id] }.join(' ')
        values << entry[:review_items].map { |item| "##{item[:issue_id]} #{item[:criterion]} #{item[:severity]}: #{item[:reason]} (#{item[:applied] ? item[:decision].decision : 'unresolved'})" }.join("\n")
        values << entry[:decision_history].map { |record| "#{record.created_at.iso8601} user ##{record.user_id} issue ##{record.issue_id} #{record.criterion} #{record.decision}: #{record.reason}" }.join("\n")
        gate = entry[:quality_gate]
        values += [@award_policy, gate&.fetch(:check), gate&.fetch(:count), gate&.fetch(:ids)&.join(' '), gate && (gate[:complete] ? 'Verified' : 'Incomplete')]
        age = entry[:age]
        values += if @award_v10ha_preview
          age.values_at(:eligible_count, :completed_count, :pending_count, :hold_excluded) + [age[:rows].size] +
            age.values_at(:unresolved_count, :gross, :hold, :net) + [age[:measured_mean]&.to_s,
              age[:complete] ? 'Verified' : 'Incomplete', age[:source_matched], age[:hidden_fields], ActiveSupport::JSON.encode(age[:ledger]),
              ActiveSupport::JSON.encode(entry[:evidence]['quality'].filter_map { |row| { id: row[:id], gates: row[:gate_streaks] } if row[:gate_streaks] })]
        else
          Array.new(15)
        end
        baseline = entry[:baseline]
        values += [entry[:delivery_denominator], baseline&.id, baseline&.user_id, baseline&.effective_on,
          baseline&.created_at&.iso8601, baseline&.source, baseline&.reason, baseline&.scope, baseline&.supersedes_id]
        values += if @award_v10ha_preview
          [ActiveSupport::JSON.encode(@award_coverage_diagnostics), *%i[missing_ids extra_ids invalid_evidence_ids].map { |key| Array(gate[key]).join(' ') },
            entry.dig(:efficiency_coverage, :status), entry.dig(:efficiency_coverage, :reason)]
        else
          Array.new(6)
        end
        out << values.map do |value|
          if value.is_a?(Rational)
            value.to_f
          elsif value.is_a?(String) && value.match?(/\A[\s]*[=+\-@]|\A[\t\r\n]/)
            "'#{value}"
          else
            value
          end
        end
      end
    end
    send_data csv, type: 'text/csv; charset=utf-8', filename: "developer_of_the_month_#{@award_month}.csv"
    response.headers['Cache-Control'] = 'private, no-store'
  end

  def render_periodic_returns(rows)
    @periodic_return_report = TicketJourneyPeriodicReturns.calculate(@periodic_report, @period_start, @period_end)
    @returns = @periodic_return_report[:expected]
    unless @metric
      @periodic_return_owners = @selected_owners.map do |owner|
        tickets = TicketJourneyPeriodicTickets.calculate(rows.select { |row| row[:owner_id] == owner.id.to_s },
          @period_start, @period_end, with_trends: false)
        { owner: owner, report: TicketJourneyPeriodicReturns.calculate(tickets, @period_start, @period_end) }
      end
      return render :periodic_returns
    end
    @detail_title = TicketJourneyPeriodicReturns::LABELS.fetch(@metric)
    records = if @trend_date
      interval = TicketJourneyPeriodicReturns.intervals(@period_start, @period_end).find { |_first, last| last == @trend_date }
      cohort = TicketJourneyPeriodicReturns.cohort_rows(@periodic_return_report[:sets]['returns_open'], *interval)
      case @metric
      when 'trend_returned', 'trend_non_merge_denominator'
        cohort.select { |row| row[:return_count].positive? }
      when 'trend_non_merge'
        cohort.select { |row| row[:events].any? { |event| event[:merge_conflict] == false } }
      when 'trend_unknown_return_reasons'
        cohort.select { |row| row[:events].any? { |event| event[:merge_conflict].nil? } }
      else
        cohort
      end
    else
      @periodic_return_report[:sets].fetch(@metric)
    end
    render_return_details(records)
  end

  def time_daily_hours(owner_id)
    return @time_owner_hours[owner_id] if @time_owner_hours.key?(owner_id)
    id = @settings['performance_weekly_hours_field_id'].to_s
    @time_weekly_field ||= UserCustomField.find_by(id: id.to_i, field_format: %w[int float]) if id.present?
    field = @time_weekly_field
    value = if field && (User.current.admin? || field.visible?)
      TicketJourneyPerformanceTime.positive(User.find_by(id: owner_id)&.custom_value_for(field.id)&.value)
    end
    daily = value / @calendar.weekdays.size if value
    if daily.nil? || daily > 24
      @time_hours_fallback << owner_id if id.present?
      daily = @calendar.hours_per_day
    end
    @time_owner_hours[owner_id] = daily
  end

  def render_time(rows)
    @revised_live_time = !@ad_hoc
    @time_report = TicketJourneyPerformanceTime.calculate(rows, as_of: @time_month || @date, month: @time_month,
      end_of_day: @revised_live_time)
    @estimate_allowance = TicketJourney::PerformanceSettings.time_threshold(@settings, 'performance_estimate_allowance')
    @sv_warning = TicketJourney::PerformanceSettings.time_threshold(@settings, 'performance_sv_warning')
    @live_owner_share = TicketJourney::PerformanceSettings.live_owner_share(@settings)
    unless @metric
      prepare_time_owner_trends
      @owner_time_report = TicketJourneyPerformanceTime.owner_report(rows, @live_owner_share, as_of: @date, end_of_day: @revised_live_time)
      @time_comparison = @selected_owners.map do |owner|
        owner_rows = rows.select { |row| row[:owner_id] == owner.id.to_s }
        { owner: owner, report: TicketJourneyPerformanceTime.calculate(owner_rows, as_of: @date, end_of_day: @revised_live_time) }
      end
      @time_sort = %w[owner open estimate spent sv].include?(params[:time_sort]) ? params[:time_sort] : 'owner'
      @time_direction = params[:time_direction] == 'desc' ? 'desc' : 'asc'
      @time_comparison.sort! do |a, b|
        value_key = @time_sort == 'spent' ? :open_spent : @time_sort.to_sym
        x = @time_sort == 'owner' ? a[:owner].name.downcase : a[:report][value_key]
        y = @time_sort == 'owner' ? b[:owner].name.downcase : b[:report][value_key]
        result = if x.nil? || y.nil?
          (x.nil? ? 1 : 0) <=> (y.nil? ? 1 : 0)
        else
          (x <=> y) * (@time_direction == 'desc' ? -1 : 1)
        end
        result.zero? ? a[:owner].id <=> b[:owner].id : result
      end
      return render(:time)
    end

    @detail_title = TicketJourneyPerformanceTime::LABELS.fetch(@metric)
    if @revised_live_time && @metric == 'time_sv'
      @detail_title = 'Effort Variance Contributors'
    elsif @revised_live_time && @metric == 'time_balance'
      @detail_title = 'Time Difference Contributors'
    end
    @group_by = TicketJourneyPerformance::DETAIL_GROUPS.key?(params[:group_by]) ? params[:group_by] : nil
    sort_keys = %w[id age due]
    sort_keys << 'spent' if performance_section_visible?(:owner_time)
    @sort = sort_keys.include?(params[:sort]) ? params[:sort] : (@metric == 'time_overdue' ? 'due' : 'id')
    @direction = params[:direction] == 'desc' ? 'desc' : 'asc'
    names = @selected_owners.to_h { |owner| [owner.id.to_s, owner.name] }
    records = @time_report[:sets].fetch(@metric).map { |row| row.merge(owner_name: names[row[:owner_id]]) }
    records.sort! do |a, b|
      group = TicketJourneyPerformance.detail_group_key(a, @group_by) <=> TicketJourneyPerformance.detail_group_key(b, @group_by) if @group_by
      next group if group && !group.zero?
      x, y = a[@sort.to_sym], b[@sort.to_sym]
      result = if x.nil? || y.nil?
        (x.nil? ? 1 : 0) <=> (y.nil? ? 1 : 0)
      else
        (x <=> y) * (@direction == 'desc' ? -1 : 1)
      end
      result.zero? ? a[:id] <=> b[:id] : result
    end
    @detail_count = records.size
    @matching_issue_ids = records.map { |row| row[:id] }
    @page_count = [(@detail_count / 100.0).ceil, 1].max
    @page = [[params[:page].to_i, 1].max, @page_count].min
    @detail_rows = records.slice((@page - 1) * 100, 100) || []
    @detail_issues = Issue.visible(User.current).where(project_id: performance_project_ids, id: @detail_rows.map { |row| row[:id] })
      .includes(:project, :tracker).index_by(&:id)
    @detail_rows.select! { |row| @detail_issues.key?(row[:id]) }
    render :time_details
  end

  def prepare_time_owner_trends
    return unless @time_owner_trends

    project_ids = performance_project_ids
    visible_time_projects = Project.where(id: project_ids).select { |project| User.current.allowed_to?(:view_time_entries, project) }.map(&:id)
    @time_trend_restricted_projects = project_ids.size - visible_time_projects.size
    dates = @time_trend.map { |point| point[:date] }
    totals = TicketJourneyPerformanceTimeTrends.logged_hours_for(visible_time_projects, @selected_owner_ids,
      dates.first.beginning_of_month, dates.last, **(@ad_hoc ? { issue_ids: ad_hoc_issue_ids } : {}))
    TicketJourneyPerformanceTimeTrends.add_logged_hours!(@time_owner_trends, totals)
    @time_trend_entries = @selected_owners.map do |owner|
      points = @time_owner_trends.fetch(owner.id.to_s)
      TicketJourneyPerformanceTimeTrends.finish!(points, time_visible: visible_time_projects.any?)
      { owner: owner, points: points }
    end
  end

  def prepare_productivity_activity_filter
    activities = TimeEntryActivity.where(project_id: nil).or(TimeEntryActivity.where(project_id: performance_project_ids))
    activities_by_name = activities.order(:name, :id).pluck(:name, :id).group_by(&:first)
    @productivity_activities = activities_by_name.map { |name, rows| [name, rows.first.last] }
    ids = @productivity_activities.map(&:last)
    requested = Array(params[:productivity_activity_ids]).map(&:to_s).to_set
    @productivity_activity_ids = ids
    @productivity_activity_label = 'All activities'
    return unless params[:filter_productivity_activities] == '1'

    selected = @productivity_activities.select { |_name, id| requested.include?(id.to_s) }
    @productivity_activity_ids = selected.map(&:last)
    return if @productivity_activity_ids == ids

    @productivity_activity_label = selected.empty? ? 'None selected' : selected.map(&:first).join(', ')
    @productivity_activity_filter = selected.flat_map { |name, _id| activities_by_name.fetch(name).map(&:last) }.to_set
  end

  def alphabetical_owners(users)
    users.to_a.sort_by { |user| [user.name.to_s.downcase, user.id] }
  end

  def render_owner_changes
    @owner_change_rows.sort_by! { |row| [-row[:changes].map { |change| change[:at].to_f }.max, row[:id]] }
    @detail_count = @owner_change_rows.size
    @page_count = [(@detail_count / 100.0).ceil, 1].max
    @page = [[params[:page].to_i, 1].max, @page_count].min
    @owner_change_rows = @owner_change_rows.slice((@page - 1) * 100, 100) || []
    visible_ids = Issue.visible(User.current).where(project_id: performance_project_ids, id: @owner_change_rows.map { |row| row[:id] }).pluck(:id).to_set
    @owner_change_rows.select! { |row| visible_ids.include?(row[:id]) }
    user_ids = @owner_change_rows.flat_map { |row| row[:changes].flat_map { |change| [change[:old_id], change[:new_id]] } }.reject(&:blank?).uniq
    @change_owner_names = User.where(id: user_ids).to_h { |user| [user.id.to_s, user.name] }
    render :owner_changes
  end

  def render_returns(rows)
    @returns = TicketJourneyPerformanceReturns.calculate(rows)
    @return_comparison = @selected_owners.map do |owner|
      { owner: owner, report: TicketJourneyPerformanceReturns.calculate(rows.select { |row| row[:owner_id] == owner.id.to_s }) }
    end
    allowed = %w[owner open incidents with_repeats repeats ratio adjusted_ratio]
    @return_sort = allowed.include?(params[:return_sort]) ? params[:return_sort] : 'owner'
    @return_direction = params[:return_direction] == 'desc' ? 'desc' : 'asc'
    @return_comparison.sort! do |a, b|
      x = @return_sort == 'owner' ? a[:owner].name.downcase : a[:report][@return_sort.to_sym]
      y = @return_sort == 'owner' ? b[:owner].name.downcase : b[:report][@return_sort.to_sym]
      if x.nil? || y.nil?
        (x.nil? ? 1 : 0) <=> (y.nil? ? 1 : 0)
      else
        comparison = (x <=> y) * (@return_direction == 'desc' ? -1 : 1)
        comparison.zero? ? a[:owner].id <=> b[:owner].id : comparison
      end
    end
    return render(:returns) unless @metric

    @detail_title = TicketJourneyPerformanceReturns::LABELS.fetch(@metric)
    render_return_details(@returns[:sets].fetch(@metric))
  end

  def render_return_details(records)
    @return_detail_sort = %w[id return_count repeat_count].include?(params[:sort]) ? params[:sort] : 'return_count'
    @direction = params[:direction] == 'asc' ? 'asc' : 'desc'
    @group_by = TicketJourneyPerformance::DETAIL_GROUPS.key?(params[:group_by]) ? params[:group_by] : nil
    names = @selected_owners.to_h { |owner| [owner.id.to_s, owner.name] }
    @detail_rows = records.map { |row| row.merge(owner_name: names[row[:owner_id]]) }
    @detail_rows.sort_by! { |row| [row[@return_detail_sort.to_sym] * (@direction == 'asc' ? 1 : -1), row[:id]] }
    if @group_by
      @detail_rows = @detail_rows.each_with_index.sort_by { |row, index| [TicketJourneyPerformance.detail_group_key(row, @group_by), index] }.map(&:first)
    end
    @detail_count = @detail_rows.size
    @page_count = [(@detail_count / 100.0).ceil, 1].max
    @page = [[params[:page].to_i, 1].max, @page_count].min
    @matching_issue_ids = @detail_rows.map { |row| row[:id] }
    @detail_rows = @detail_rows.slice((@page - 1) * 100, 100) || []
    @detail_issues = Issue.visible(User.current).where(project_id: performance_project_ids, id: @detail_rows.map { |row| row[:id] }).includes(:project, :tracker).index_by(&:id)
    @detail_rows.select! { |row| @detail_issues.key?(row[:id]) }
    render :return_details
  end

  def candidate_issues(scope, owner_ids)
    TicketJourneyPerformance.candidate_scope(scope, owner_ids)
  end

  def discover_owner_ids(scope)
    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    owners = Set.new
    scanned = 0
    Issue.uncached do
      scope.find_in_batches(batch_size: TicketJourneyPerformance::BATCH_SIZE) do |batch|
        scanned += batch.size
        field_values = TicketJourneyPerformance.batch_field_values(batch)
        batch.each do |issue|
          value = field_values.fetch(issue.id).find { |entry| entry.custom_field.id == 57 }
          next unless value
          owner = TicketJourneyPerformance.owner_at(issue, [], @date, owner_value: value.value.to_s)
          owners << owner if owner.present?
        end
      end
    end
    Rails.logger.info("Performance owner discovery: #{(Process.clock_gettime(Process::CLOCK_MONOTONIC) - started).round(3)}s (scanned=#{scanned})")
    owners
  end

  # Redmine's nested-set bounds include every depth, without recursively loading
  # project objects. Visibility and Issue.visible still apply independently.
  # A subquery avoids duplicate tickets/users belonging to multiple memberships.
  def performance_visible_project_scope
    TicketJourney::DashboardScope.projects(@project, User.current)
  end

  def developer_award_allowed?(project)
    return false unless User.current.logged? && User.current.allowed_to?(TicketJourney::DeveloperAward::PERMISSION, project)
    developer_award_source_allowed?(project)
  end

  def developer_award_source_allowed?(project)
    return true if User.current.admin?
    access = TicketJourney::PerformanceAccess
    # Award comparisons cannot bypass the source tabs' configured comparison
    # and headline section restrictions, including on descendants.
    { 'tickets' => [%i[comparisons plan_actual], %w[expected completed]],
      'returns' => [%i[comparisons periodic_summary], %w[returns_open returns_0 return_incidents repeats_all]],
      'time' => [%i[comparisons periodic_overview], %w[efficiency owner_dtc]] }.all? do |tab, (sections, metrics)|
      section_levels = sections.map { |section| access.section_level(performance_access_settings, tab, section) }
      detail_levels = metrics.map { |metric| access.detail_level(performance_access_settings, tab, 'periodic', metric) }
      required = (section_levels + detail_levels).compact
      required |= performance_levels(tab) if project.id != @project.id
      (required - access.granted_levels(User.current, project, tab)).empty?
    end
  end

  def developer_award_source_link?(tab, metric)
    return false unless performance_mode_visible?('periodic')
    return false unless performance_detail_visible?(metric, tab, 'periodic')
    !@award_scope_differences.key?(tab)
  end

  # Compare source permissions without loading issues or time entries. The
  # confidential award grant is checked at the selected report project, while
  # every contributing project must satisfy all source-access requirements.
  def prepare_developer_award_scope
    @award_project_ids = performance_project_ids.pluck(:id).sort
    projects = performance_visible_project_scope.to_a
    @developer_award_source_ids = %w[tickets returns time].to_h do |tab|
      [tab, performance_source_project_ids(projects.select { |project| performance_mode_visible?('periodic', project) }, tab).sort]
    end
    @award_scope_differences = @developer_award_source_ids.each_with_object({}) do |(tab, ids), differences|
      next if ids == @award_project_ids
      differences[tab] = { source_only: ids - @award_project_ids, award_only: @award_project_ids - ids }
    end
  end

  def performance_source_project_ids(scope, tab)
    return scope.map(&:id) if User.current.admin?
    required = performance_levels(tab)
    scope.select do |project|
      (required - TicketJourney::PerformanceAccess.granted_levels(User.current, project, tab)).empty?
    end.map(&:id)
  end

  def performance_project_ids
    scope = performance_visible_project_scope
    if @developer_award
      ids = @developer_award_project_access_ids ||= scope.select { |project| developer_award_source_allowed?(project) }.map(&:id)
      return scope.where(id: ids).select(:id)
    end
    return scope.select(:id) if !@performance_tab || User.current.admin?

    # Use the same project population for summaries and drill-downs. A report
    # opened at the parent must not increase access to a child's data.
    ids = @performance_project_access_ids ||= begin
      projects = scope.select do |project|
        mode_allowed = @ad_hoc ? User.current.allowed_to?(:view_performance_ad_hoc, project) : performance_mode_visible?(@dashboard_type, project)
        mode_allowed && (@performance_tab != 'qa' || User.current.allowed_to?(:view_performance_qa, project))
      end
      performance_source_project_ids(projects, @performance_tab)
    end
    scope.where(id: ids).select(:id)
  end

  def performance_access_settings
    @performance_access_settings ||= Setting.plugin_redmine_ticket_journey
  end

  def performance_levels(tab)
    (@performance_levels ||= {})[tab] ||= TicketJourney::PerformanceAccess.granted_levels(User.current, @project, tab)
  end

  def performance_tab_visible?(tab)
    (tab != 'qa' || User.current.allowed_to?(:view_performance_qa, @project)) && performance_levels(tab).any?
  end

  def performance_section_visible?(section)
    required = TicketJourney::PerformanceAccess.section_level(performance_access_settings, @performance_tab, section)
    @performance_access_levels&.include?(required)
  end

  def performance_detail_visible?(metric, tab = @performance_tab, mode = @dashboard_type)
    required = TicketJourney::PerformanceAccess.detail_level(performance_access_settings, tab, mode, metric)
    performance_levels(tab).include?(required)
  end

  def find_project
    @project = Project.find(params[:project_id])
  end

  def monthly_target(id, owner = @owner)
    fields = (@monthly_target_fields ||= {})
    field = fields.fetch(id.to_i) { fields[id.to_i] = UserCustomField.find_by(id: id.to_i) }
    return unless field && %w[int float].include?(field.field_format)
    # Do not disclose private user fields to dashboard viewers.
    return unless User.current.admin? || field.visible?
    value = Float(owner.custom_value_for(field.id)&.value.to_s, exception: false)
    value if value && value.finite? && value.positive?
  end
end
