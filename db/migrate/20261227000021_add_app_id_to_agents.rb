class AddAppIdToAgents < ActiveRecord::Migration[8.1]
  def up
    add_reference :agents, :app, foreign_key: true, index: true

    execute <<~SQL.squish
      UPDATE agents
      SET app_id = sub.app_id
      FROM (
        SELECT DISTINCT ON (agent_id) agent_id, app_id
        FROM app_memberships
        ORDER BY agent_id, created_at ASC, id ASC
      ) AS sub
      WHERE agents.id = sub.agent_id
        AND agents.app_id IS NULL
    SQL

    orphaned_count = select_value("SELECT COUNT(*) FROM agents WHERE app_id IS NULL").to_i
    if orphaned_count.positive?
      raise ActiveRecord::IrreversibleMigration, "Found #{orphaned_count} agent(s) without an app_membership. Assign an app_id before enforcing NOT NULL."
    end

    change_column_null :agents, :app_id, false
  end

  def down
    remove_reference :agents, :app, foreign_key: true
  end
end
