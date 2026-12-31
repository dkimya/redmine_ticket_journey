require_relative 'lib/ticket_journey/return_count'
require_relative 'lib/ticket_journey/issue_patch'
require_relative 'lib/ticket_journey/return_reason_workflow'
require_relative 'lib/ticket_journey/issue_query_patch'
require_relative 'lib/ticket_journey/hooks'
require_relative 'lib/ticket_journey/performance_settings'
require_relative 'lib/ticket_journey/performance_access'
require_relative 'lib/ticket_journey/developer_award'
require_relative 'lib/ticket_journey/developer_award_age'
require_relative 'lib/ticket_journey/developer_award_streak'
require_relative 'lib/ticket_journey/developer_award_review'
require_relative 'lib/ticket_journey/dashboard_scope'
require_relative 'lib/ticket_journey/working_calendar'

Setting.include TicketJourney::PerformanceSettings unless Setting < TicketJourney::PerformanceSettings

# Redmine's plugin loader already runs init.rb inside its to_prepare callback.
# Apply patches here so they are available on the first boot and after reloads.
Issue.prepend TicketJourney::IssuePatch unless Issue < TicketJourney::IssuePatch
unless Issue < TicketJourney::ReturnReasonWorkflow
  Issue.prepend TicketJourney::ReturnReasonWorkflow
  Issue.validate :tj_validate_return_reason
end
Journal.prepend TicketJourney::ReturnReasonJournalPatch unless Journal < TicketJourney::ReturnReasonJournalPatch
IssueQuery.prepend TicketJourney::IssueQueryPatch unless IssueQuery < TicketJourney::IssueQueryPatch

# Use Redmine's column registry rather than wrapping available_columns. Legacy
# plugins that alias that method (including Kanban) can recurse into a prepend.
unless IssueQuery.available_columns.any? { |column| column.name == :tj_return_count }
  IssueQuery.available_columns << QueryColumn.new(
    :tj_return_count, caption: :field_tj_return_count,
    sortable: -> { TicketJourney::ReturnCount.sql }, default_order: 'desc'
  )
end

Redmine::Plugin.register :redmine_ticket_journey do
  name        'PMO Dashboard'
  author      'Manage Petro'
  description 'Calculates V10 ticket journey durations, return counters, and calendar totals by tracker family.'
  version     '1.0.0'
  url         ''
  author_url  ''

  requires_redmine version_or_higher: '6.0.0'
  settings default: { 'performance_count_field_id' => '', 'performance_weight_field_id' => '', 'performance_delivery_target' => '93',
                      'performance_working_weekdays' => %w[1 2 3 4 5], 'performance_hours_per_day' => '8',
                      'performance_holidays' => '', 'performance_weekly_hours_field_id' => '',
                      'performance_estimate_allowance' => '10', 'performance_sv_warning' => '10',
                      'performance_periodic_dtc_target' => '7', 'performance_periodic_priority_dtc_target' => '3',
                      'performance_periodic_owner_share' => '90', 'performance_periodic_development_activity_ids' => [],
                      'award_v10ha_baseline_setter_ids' => '', TicketJourney::PerformanceAccess::SETTING => {} }.merge(TicketJourney::DeveloperAward::DEFAULTS),
           partial: 'settings/ticket_journey_performance'

  # Register as a project module so it appears in Settings > Modules.
  project_module :ticket_journey do
    TicketJourney::PerformanceAccess::TABS.each_key do |tab|
      TicketJourney::PerformanceAccess::LEVELS.each do |level|
        permission TicketJourney::PerformanceAccess.permission(tab, level), { performance_dashboard: [:index] }, read: true
      end
    end
    permission :view_performance_ad_hoc, {}, read: true, require: :member
    permission :view_performance_live, {}, read: true
    permission :view_performance_periodic, {}, read: true
    permission :view_performance_qa, {}, read: true
    permission :manage_qa_scoring_corrections, { performance_dashboard: [:qa_correction] }, require: :member
    permission :manage_return_reason_assignments, { performance_dashboard: [:qa_reason_assignment], ticket_journey: [:return_reason_assignment] }, require: :member
    # Deliberately not granted by any migration or existing Performance role.
    permission :view_developer_of_the_month, { performance_dashboard: [:developer_award] }, read: true, require: :member
    permission :manage_developer_award_decisions, { performance_dashboard: [:developer_award_resolution] }, require: :member
    permission :manage_developer_award_v10ha_baselines, { performance_dashboard: [:developer_award_baseline] }, require: :member
    permission :manage_developer_award_v10ha_reviews, { performance_dashboard: [:developer_award_v10ha_review] }, require: :member
    permission :view_ticket_journey, { ticket_journey: [:index, :show, :export, :pmo_control, :executive_overview, :executive_team_performance, :executive_bug_quality_risk, :executive_technical_debt, :sprint_delivery, :planning_estimation, :owner_returns, :qa_returns, :consecutive_returns, :owner_workload, :status_snapshot, :time_utilization, :aging_risk, :priority_risk, :cycle_distribution, :flow_report, :project_health, :release_readiness, :bug_analysis, :data_quality, :original_sprint] }, read: true
  end

  # Add a menu item under the project menu.
  menu :project_menu, :performance_dashboard,
       { controller: 'performance_dashboard', action: 'index' },
       caption: 'Performance', after: :ticket_journey, param: :project_id
  menu :project_menu,
       :ticket_journey,
       { controller: 'ticket_journey', action: 'pmo_control' },
       caption: 'PMO Dashboard',
       after:   :activity,
       param:   :project_id
end
