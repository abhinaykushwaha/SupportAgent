class CreatePlatformAdminsPlansAndAppApprovals < ActiveRecord::Migration[8.1]
  def change
    create_table :platform_admins do |t|
      t.string :email, null: false
      t.string :password_digest, null: false
      t.string :name, null: false
      t.string :otp_secret
      t.boolean :otp_required_for_login, null: false, default: false
      t.boolean :active, null: false, default: true
      t.datetime :last_login_at

      t.timestamps
    end
    add_index :platform_admins, :email, unique: true

    create_table :platform_admin_sessions do |t|
      t.references :platform_admin, null: false, foreign_key: true
      t.string :token_digest, null: false
      t.string :ip_address
      t.string :user_agent
      t.boolean :otp_verified, null: false, default: false
      t.datetime :expires_at, null: false

      t.timestamps
    end
    add_index :platform_admin_sessions, :token_digest, unique: true
    add_index :platform_admin_sessions, :expires_at

    create_table :plans do |t|
      t.string :slug, null: false
      t.string :name, null: false
      t.string :tagline
      t.integer :price_monthly_inr, null: false, default: 0
      t.integer :max_agents, null: false, default: 2
      t.integer :max_monthly_conversations, null: false, default: 500
      t.boolean :ai_bot_enabled, null: false, default: false
      t.boolean :data_tools_enabled, null: false, default: false
      t.boolean :email_threading_enabled, null: false, default: false
      t.boolean :popular, null: false, default: false
      t.integer :position, null: false, default: 0
      t.boolean :active, null: false, default: true

      t.timestamps
    end
    add_index :plans, :slug, unique: true

    add_reference :apps, :plan, foreign_key: true
    add_column :apps, :approval_status, :string, null: false, default: "approved"
    add_column :apps, :terms_accepted_at, :datetime
    add_column :apps, :privacy_policy_version, :string
    add_column :apps, :approved_at, :datetime
    add_reference :apps, :approved_by_admin, foreign_key: { to_table: :platform_admins }
    add_column :apps, :rejection_reason, :string
    add_column :apps, :owner_email, :string

    add_index :apps, :approval_status
  end
end
