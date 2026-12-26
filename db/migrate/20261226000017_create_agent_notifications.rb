class CreateAgentNotifications < ActiveRecord::Migration[8.1]
  def change
    create_table :agent_notifications do |t|
      t.references :app, null: false, foreign_key: true
      t.references :agent, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.string :kind, null: false, default: "conversation_alert"
      t.string :title, null: false
      t.string :body
      t.datetime :read_at
      t.timestamps
    end

    add_index :agent_notifications, [ :agent_id, :read_at, :created_at ], name: "index_agent_notifs_on_agent_read_created"
    add_index :agent_notifications, [ :app_id, :agent_id, :conversation_id ], name: "index_agent_notifs_on_app_agent_conv"
  end
end
