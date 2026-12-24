module TicketJourney
  class Hooks < Redmine::Hook::ViewListener
    render_on :view_issues_show_details_bottom, partial: 'ticket_journey/issue_return_count'

    def view_layouts_base_html_head(context)
      controller = context[:controller]
      return unless controller&.controller_name == 'roles' && %w[new create edit update].include?(controller.action_name)

      context[:hook_caller].javascript_include_tag('performance_role_matrix', plugin: 'redmine_ticket_journey', defer: true)
    end
  end
end
