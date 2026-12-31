class GrantProjectManagerPerformanceAdHocAccess < ActiveRecord::Migration[7.2]
  def up
    Role.where(name: 'Project Manager').find_each do |role|
      role.update!(permissions: role.permissions | [:view_performance_ad_hoc])
    end
  end

  # Retain any role changes made after the initial grant.
  def down
  end
end
