class CreatePromotionalCampaigns < ActiveRecord::Migration[8.1]
  def change
    create_table :promotional_campaigns do |t|
      t.references :app, null: false, foreign_key: true
      t.string :public_uid, null: false
      t.string :name, null: false
      t.string :occasion_type, null: false, default: "custom"
      t.string :theme_preset, null: false, default: "clean_minimal"
      t.jsonb :target_countries, null: false, default: [ "ALL" ]
      t.string :headline, null: false
      t.text :subtext
      t.string :discount_code
      t.string :cta_label
      t.string :cta_url
      t.datetime :starts_at
      t.datetime :ends_at
      t.boolean :active, null: false, default: true
      t.integer :priority, null: false, default: 0
      t.boolean :show_top_banner, null: false, default: true
      t.boolean :enable_marquee, null: false, default: true
      t.boolean :show_countdown, null: false, default: true
      t.boolean :enable_3d_atmosphere, null: false, default: true
      t.string :accent_color
      t.timestamps
    end

    add_index :promotional_campaigns, :public_uid, unique: true
    add_index :promotional_campaigns, [ :app_id, :active, :priority ], name: "idx_promo_campaigns_app_active_priority"
    add_index :promotional_campaigns, [ :starts_at, :ends_at ], name: "idx_promo_campaigns_schedule"
  end
end
