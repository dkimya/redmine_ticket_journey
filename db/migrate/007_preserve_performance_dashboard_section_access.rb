class PreservePerformanceDashboardSectionAccess < ActiveRecord::Migration[7.2]
  def up
    Role.find_each do |role|
      permissions = role.permissions
      additions = []
      if permissions.any? { |permission| permission.to_s.match?(/\Aview_performance_(tickets|returns|time|qa)_level_[123]\z/) }
        additions.concat(%i[view_performance_live view_performance_periodic])
      end
      if permissions.any? { |permission| permission.to_s.match?(/\Aview_performance_qa_level_[123]\z/) }
        additions << :view_performance_qa
      end
      updated = permissions | additions
      role.update!(permissions: updated) unless updated == permissions
    end
  end

  # Preserve role edits on rollback.
  def down
  end
end
