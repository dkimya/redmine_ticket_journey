class PreservePerformanceDashboardRoleAccess < ActiveRecord::Migration[7.2]
  def up
    Role.find_each do |role|
      next unless role.permissions.include?(:view_performance_dashboard)

      levels = %i[tickets returns time qa].map { |tab| :"view_performance_#{tab}_level_3" }
      role.update!(permissions: role.permissions | levels)
    end
  end

  # Preserve any role decisions made since the migration.
  def down
  end
end
