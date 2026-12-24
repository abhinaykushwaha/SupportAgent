class CreateAgents < ActiveRecord::Migration[8.1]
  def change
    create_table :agents do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :name, null: false
      t.string :role, null: false, default: "agent"
      t.string :otp_secret
      t.boolean :otp_required_for_login, null: false, default: false
      t.boolean :active, null: false, default: true
      t.datetime :last_login_at

      t.timestamps
    end

    add_index :agents, :email, unique: true

    create_table :app_memberships do |t|
      t.references :app, null: false, foreign_key: true
      t.references :agent, null: false, foreign_key: true
      t.string :role, null: false, default: "agent"

      t.timestamps
    end

    add_index :app_memberships, [ :app_id, :agent_id ], unique: true
  end
end
