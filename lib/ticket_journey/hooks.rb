module TicketJourney
  class Hooks < Redmine::Hook::ViewListener
    render_on :view_issues_show_details_bottom, partial: 'ticket_journey/issue_return_count'

    def view_layouts_base_html_head(context)
      controller = context[:controller]
      if controller&.controller_name == 'issues' && %w[show edit update].include?(controller.action_name)
        return context[:hook_caller].javascript_include_tag('return_reason_workflow', plugin: 'redmine_ticket_journey', defer: true)
      end
      return unless controller&.controller_name == 'roles' && %w[new create edit update].include?(controller.action_name)

      context[:hook_caller].javascript_include_tag('performance_role_matrix', plugin: 'redmine_ticket_journey', defer: true)
    end

    def view_issues_form_details_top(context)
      issue = context[:issue]
      return unless issue&.persisted?
      configured = IssueCustomField.find_by(id: TicketJourneyController::RETURN_REASON_CF_ID)
      return unless ReturnReasonWorkflow.return_reason_field?(configured)

      field = issue.visible_custom_field_values.find { |value| value.custom_field_id == configured.id }
      context[:hook_caller].hidden_field_tag('ticket_journey_return_reason_confirmed', '',
        data: { tj_return_reason: true, original_status_id: issue.status_id_in_database,
                original_reason: field&.value_was.to_s, reason_field_id: TicketJourneyController::RETURN_REASON_CF_ID,
                returned_status_ids: IssueStatus.all.select { |status| ReturnCount.status_role(status.name) == :returned }.map(&:id).join(',') })
    end

    def controller_issues_edit_before_save(context)
      # API callers supply CF 66 explicitly in the native safe attributes.
      # HTML forms additionally prove the selector was deliberately chosen.
      if context[:request]&.format&.html?
        context[:issue].tj_confirm_return_reason_from_form(context[:params][:ticket_journey_return_reason_confirmed])
      end
    end
  end
end
