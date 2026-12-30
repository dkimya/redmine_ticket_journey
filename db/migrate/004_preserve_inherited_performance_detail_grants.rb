class PreserveInheritedPerformanceDetailGrants < ActiveRecord::Migration[7.2]
  def up
    Role.find_each do |role|
      permissions = role.permissions.dup
      %w[tickets returns time qa].each do |tab|
        levels = (1..3).map { |level| :"view_performance_#{tab}_level_#{level}" }
        highest = levels.rindex { |permission| permissions.include?(permission) }
        permissions |= levels.take(highest + 1) if highest
      end
      role.update!(permissions: permissions) unless permissions == role.permissions
    end
  end

  # Keep explicit grants and any subsequent role edits on rollback.
  def down
  end
end
