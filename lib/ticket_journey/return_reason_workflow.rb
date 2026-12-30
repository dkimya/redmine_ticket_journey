module TicketJourney
  # Require an explicit, native-permitted CF 66 value for each new transition
  # to Returned. Keep the persisted last value for legacy current-value reports.
  module ReturnReasonWorkflow
    def self.return_reason_field?(field)
      field && field.id == TicketJourneyController::RETURN_REASON_CF_ID && field.name.casecmp?('Return Reason')
    end

    def safe_attributes=(attributes, user = User.current)
      @tj_submitted_return_reason = nil
      raw = attributes.respond_to?(:to_unsafe_hash) ? attributes.to_unsafe_hash : attributes
      result = super
      return result unless raw.is_a?(Hash) && tj_return_reason_required?

      attrs = raw.with_indifferent_access
      return result unless attrs[:status_id].to_s == status_id.to_s

      key = TicketJourneyController::RETURN_REASON_CF_ID.to_s
      submitted = []
      values = attrs[:custom_field_values]
      values = values.stringify_keys if values.is_a?(Hash)
      allowed = safe_attribute_names(user)
      submitted << values[key] if allowed.include?('custom_field_values') && values.is_a?(Hash) && values.key?(key)
      Array(attrs[:custom_fields]).each do |entry|
        next unless allowed.include?('custom_fields')

        submitted << entry['value'] if entry.is_a?(Hash) && entry['id'].to_s == key && entry.key?('value')
      end
      reason = submitted.first
      if reason.is_a?(String) && reason.present? && submitted.all? { |value| value == reason } &&
          editable_custom_field_values(user).any? { |value| value.custom_field_id.to_s == key && value.value == reason }
        @tj_submitted_return_reason = reason
      end
      result
    end

    # HTML single-issue edits must confirm the selection in the form, rather
    # than silently submitting the previously populated native custom field.
    def tj_confirm_return_reason_from_form(value)
      @tj_submitted_return_reason = nil unless value.present? && value == @tj_submitted_return_reason
    end

    def tj_return_reason_required?
      persisted? && will_save_change_to_status_id? &&
        ReturnCount.status_role(status&.name) == :returned &&
        available_custom_fields.any? { |field| ReturnReasonWorkflow.return_reason_field?(field) }
    end

    # Used only by the new journal, during the same atomic issue save.
    def tj_return_reason_for_journal
      @tj_validated_return_reason
    end

    def tj_capture_return_journal_details(status_detail, reason_detail)
      @tj_return_journal_details = [status_detail, reason_detail]
    end

    def reload(*args, **kwargs)
      @tj_submitted_return_reason = @tj_validated_return_reason = nil
      @tj_return_journal_details = nil
      super
    end

    private

    def tj_validate_return_reason
      @tj_validated_return_reason = nil
      @tj_return_journal_details = nil
      return unless tj_return_reason_required?

      key = TicketJourneyController::RETURN_REASON_CF_ID
      reason = @tj_submitted_return_reason
      journal = current_journal
      editable = journal && journal.new_record? && journal.user &&
        editable_custom_field_values(journal.user).any? { |value| value.custom_field_id == key && value.value == reason }
      if reason.blank? || !editable
        errors.add(:base, 'Select a Return Reason for this return before saving.')
      else
        @tj_validated_return_reason = reason
      end
    end

    def create_journal
      result = super
      if @tj_validated_return_reason
        status_detail, reason_detail = @tj_return_journal_details
        unless status_detail&.persisted? && reason_detail&.persisted? &&
            status_detail.journal_id == reason_detail.journal_id && reason_detail.value == @tj_validated_return_reason
          errors.add(:base, 'The Return Reason could not be recorded in the return journal.')
          raise ActiveRecord::RecordInvalid.new(self)
        end
      end
      result
    ensure
      @tj_submitted_return_reason = @tj_validated_return_reason = nil
      @tj_return_journal_details = nil
    end
  end

  # Redmine records changed custom values itself. An explicitly selected
  # identical value normally has no detail; add one to the existing status
  # journal, never a second journal or a synthetic status change.
  module ReturnReasonJournalPatch
    private

    def journalize_changes
      super
      issue = journalized
      return unless issue.is_a?(Issue) && issue.current_journal.equal?(self)

      reason = issue.tj_return_reason_for_journal
      return if reason.blank?
      status_detail = details.find { |detail| detail.property == 'attr' && detail.prop_key == 'status_id' && detail.value.to_s == issue.status_id.to_s }
      return unless status_detail

      key = TicketJourneyController::RETURN_REASON_CF_ID.to_s
      reason_detail = details.find { |detail| detail.property == 'cf' && detail.prop_key.to_s == key }
      unless reason_detail
        add_custom_field_detail(key, reason, reason)
        reason_detail = details.last
      end
      issue.tj_capture_return_journal_details(status_detail, reason_detail)
    end
  end
end
