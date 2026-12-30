module TicketJourney
  module PerformanceAccess
    TABS = { 'tickets' => 'Tickets', 'returns' => 'Returns', 'time' => 'Time', 'qa' => 'QA / Testers' }.freeze
    LEVELS = [1, 2, 3].freeze
    SETTING = 'performance_detail_levels'.freeze

    # Each view uses these stable identifiers, so renaming a label does not
    # reset a saved assignment.
    SECTIONS = {
      'tickets' => {
        open: [1, 'Live — Open tickets and deadline summary'],
        delivery: [1, 'Live — Delivery metrics and monthly delivered totals'],
        team_trends: [1, 'Team ticket and delivery trends'],
        comparisons: [2, 'Owner comparison and individual ticket trends'],
        plan_actual: [1, 'Periodic — Plan / Actual Results'],
        expected_work: [1, 'Periodic — Expected Work and Actual Delivery'],
        completion: [1, 'Periodic — Expectation vs Actual and completion'],
        debt: [1, 'Periodic — Debt Summary'],
        breakdown: [2, 'Periodic — Workload, completion and debt breakdowns'],
        coverage: [2, 'Periodic — Data Quality and Scope'],
        deadline: [2, 'Periodic — Deadline Performance at RED']
      },
      'returns' => {
        summary: [1, 'Return Quality Summary and return rate totals'],
        periodic_summary: [1, 'Periodic — Expected Done and Total Done return quality'],
        distribution: [1, 'Return and consecutive-return distributions'],
        trends: [1, 'Team return trends and completion cohorts'],
        comparisons: [2, 'Owner comparisons and individual return trends'],
        coverage: [2, 'Population and Data Quality'],
        audit: [3, 'Return reason breakdown and event history']
      },
      'time' => {
        age: [1, 'Live — Open ticket age and priority distributions'],
        effort: [1, 'Live — Team effort variance and deadline performance'],
        productivity: [1, 'Live — Team delivered complexity per logged hour'],
        planned_effort: [2, 'Live — Planned-effort breakdown'],
        activity: [2, 'Live — Points per hour by activity'],
        comparable_hours: [2, 'Live — Comparable hours and estimate balance'],
        comparisons: [2, 'Owner time comparison and individual trends'],
        owner_time: [3, 'Live — Ticket Owner Time effort and estimate details'],
        periodic_overview: [1, 'Periodic — Team Time Performance and Plan / Actual'],
        periodic_trends: [1, 'Periodic — Team DTC, logged time and efficiency trends'],
        expected_work: [1, 'Periodic — Expected Work Completion'],
        expected_hours: [2, 'Periodic — Expected workload and hours reconciliation'],
        monthly_efficiency: [2, 'Periodic — Team monthly CW/h and coverage'],
        ticket_cost: [3, 'Periodic — Ticket Cost (Plan vs Actual)'],
        user_logs: [3, 'Periodic — User Logged Hours and activity mix'],
        coverage: [3, 'Periodic — Coverage and Settings audit details'],
        work_rework: [2, 'Work / Rework totals and phase breakdown'],
        work_rework_audit: [3, 'Per-ticket Work / Rework event details']
      },
      'qa' => {
        totals: [1, 'QA totals and score trends'],
        queue_totals: [1, 'Test queue totals'],
        time_summary: [1, 'Calendar duration and processed CW/h summaries'],
        comparisons: [2, 'Tester comparisons'],
        workflow: [2, 'QA and QA-L2 workflow breakdowns'],
        queue_assignees: [2, 'Test Queue by assignee'],
        task_feedback: [2, 'Task Feedback'],
        false_pass_audit: [3, 'False Test Pass event evidence'],
        escape_audit: [3, 'Test Escape scoring evidence'],
        corrections_history: [3, 'Scoring correction history']
      }
    }.freeze

    SENSITIVE_DETAILS = {
      ['tickets', 'periodic'] => %w[extraordinary],
      ['returns', 'live'] => %w[return_incidents non_merge_incidents unknown_return_reasons],
      ['returns', 'periodic'] => %w[return_incidents non_merge_incidents unknown_return_reasons total_return_incidents total_non_merge_incidents total_unknown_return_reasons trend_non_merge trend_unknown_return_reasons],
      ['time', 'live'] => %w[time_sv time_balance time_delivered time_active time_archived time_open],
      ['time', 'periodic'] => %w[ticket_cost ownership_review reassigned time_mix other_hours total_hours daily_hours expected_done_hours expected_done_all expected_work_hours unclassified archived_hours ongoing_hours excluded_hours],
      ['qa', 'shared'] => %w[false_passes escapes score work rework hours]
    }.freeze

    def self.permission(tab, level)
      "view_performance_#{tab}_level_#{level}".to_sym
    end

    def self.granted_levels(user, project, tab)
      LEVELS.select { |level| user.allowed_to?(permission(tab, level), project) }
    end

    def self.granted_level(user, project, tab)
      granted_levels(user, project, tab).last.to_i
    end

    def self.detail_labels(tab, mode)
      case [tab, mode]
      when ['tickets', 'live'] then TicketJourneyPerformance::DETAIL_LABELS.except('matching')
      when ['tickets', 'periodic'] then TicketJourneyPeriodicTickets::LABELS.except('matching')
      when ['tickets', 'ad_hoc'] then { 'matching' => 'Matching Tickets' }
      when ['returns', 'live'] then TicketJourneyPerformanceReturns::LABELS.merge(owner_change_label)
      when ['returns', 'periodic'] then TicketJourneyPeriodicReturns::LABELS
      when ['time', 'live'] then TicketJourneyPerformanceTime::LABELS.merge(owner_change_label)
      when ['time', 'periodic'] then TicketJourneyPeriodicTime::LABELS
      when ['qa', 'shared'] then TicketJourneyQaDashboardSummary::METRICS
      else {}
      end
    end

    def self.owner_change_label
      TicketJourneyPerformance::DETAIL_LABELS.slice('owner_changes')
    end

    def self.detail_mode(tab, mode, metric)
      return 'shared' if tab == 'qa'
      return 'ad_hoc' if tab == 'tickets' && metric == 'matching'

      mode
    end

    def self.detail_key(tab, mode, metric)
      "#{tab}.#{detail_mode(tab, mode, metric)}.#{metric}"
    end

    def self.detail_level(settings, tab, mode, metric)
      mode = detail_mode(tab, mode, metric)
      return unless detail_labels(tab, mode).key?(metric)

      default = metric == 'owner_changes' || SENSITIVE_DETAILS.fetch([tab, mode], []).include?(metric) ? 3 : 2
      configured_level(settings, detail_key(tab, mode, metric), default)
    end

    def self.section_level(settings, tab, section)
      entry = SECTIONS.fetch(tab, {})[section]
      configured_level(settings, "#{tab}.section.#{section}", entry.first) if entry
    end

    def self.configured_level(settings, key, default)
      values = settings[SETTING]
      value = values[key].to_s if values.is_a?(Hash)
      %w[1 2 3].include?(value) ? value.to_i : default
    end

    def self.catalog(tab)
      sections = SECTIONS.fetch(tab).map { |key, (level, label)| ["#{tab}.section.#{key}", label, level] }
      modes = tab == 'qa' ? %w[shared] : %w[live periodic ad_hoc]
      sections + modes.flat_map do |mode|
        detail_labels(tab, mode).map do |metric, label|
          [detail_key(tab, mode, metric), "#{mode == 'ad_hoc' ? 'Ad-Hoc' : mode.capitalize} — #{label}",
           detail_level({}, tab, mode, metric)]
        end
      end
    end
  end
end
