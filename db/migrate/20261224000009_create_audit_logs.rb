class CreateAuditLogs < ActiveRecord::Migration[8.1]
  def change
    create_table :audit_logs do |t|
      t.references :app, foreign_key: true
      t.string :actor_type, null: false
      t.bigint :actor_id
      t.string :action, null: false
      t.string :target_type
      t.bigint :target_id
      t.jsonb :metadata, null: false, default: {}
      t.string :ip_address
      t.datetime :created_at, null: false
    end

    add_index :audit_logs, [ :app_id, :created_at ]
    add_index :audit_logs, [ :actor_type, :actor_id ]
    add_index :audit_logs, :action
  end
end
