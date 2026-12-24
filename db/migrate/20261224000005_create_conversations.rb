class CreateConversations < ActiveRecord::Migration[8.1]
  def change
    create_table :conversations do |t|
      t.references :app, null: false, foreign_key: true
      t.references :contact, null: false, foreign_key: true
      t.references :assigned_agent, foreign_key: { to_table: :agents }
      t.string :status, null: false, default: "bot"
      t.string :priority, null: false, default: "normal"
      t.string :channel, null: false, default: "widget"
      t.string :subject
      t.boolean :bot_muted, null: false, default: false
      t.string :handoff_reason
      t.datetime :last_message_at
      t.datetime :resolved_at

      t.timestamps
    end

    add_index :conversations, [ :app_id, :status, :priority ]
    add_index :conversations, [ :app_id, :contact_id ]
    add_index :conversations, [ :app_id, :assigned_agent_id ]
    add_index :conversations, [ :app_id, :last_message_at ]
  end
end
