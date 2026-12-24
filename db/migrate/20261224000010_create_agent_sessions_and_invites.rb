class CreateAgentSessionsAndInvites < ActiveRecord::Migration[8.1]
  def change
    create_table :agent_sessions do |t|
      t.references :agent, null: false, foreign_key: true
      t.string :token_digest, null: false
      t.string :ip_address
      t.string :user_agent
      t.boolean :otp_verified, null: false, default: false
      t.datetime :expires_at, null: false

      t.timestamps
    end

    add_index :agent_sessions, :token_digest, unique: true
    add_index :agent_sessions, :expires_at

    create_table :agent_invites do |t|
      t.references :app, foreign_key: true
      t.references :invited_by, null: false, foreign_key: { to_table: :agents }
      t.string :email, null: false
      t.string :role, null: false, default: "agent"
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false
      t.datetime :accepted_at

      t.timestamps
    end

    add_index :agent_invites, :token_digest, unique: true
    add_index :agent_invites, :email

    create_table :widget_sessions do |t|
      t.references :app, null: false, foreign_key: true
      t.references :contact, null: false, foreign_key: true
      t.string :token_digest, null: false
      t.datetime :expires_at, null: false

      t.timestamps
    end

    add_index :widget_sessions, :token_digest, unique: true
    add_index :widget_sessions, :expires_at
  end
end
