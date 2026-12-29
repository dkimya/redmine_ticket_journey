module TicketJourney
  # Common project population for native dashboards. A disabled module excludes
  # that project, not an otherwise enabled descendant. Closed branches remain
  # excluded at every depth. Report-specific and native data access still apply.
  module DashboardScope
    def self.projects(root, user)
      Project.visible(user)
        .where('projects.lft >= ? AND projects.rgt <= ?', root.lft, root.rgt)
        .where(id: EnabledModule.where(name: 'ticket_journey').select(:project_id))
        .where(<<~SQL, Project::STATUS_CLOSED)
          NOT EXISTS (
            SELECT 1 FROM projects closed_branch
            WHERE closed_branch.status = ?
              AND closed_branch.lft <= projects.lft
              AND closed_branch.rgt >= projects.rgt
          )
        SQL
    end
  end
end
