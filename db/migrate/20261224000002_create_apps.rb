class CreateApps < ActiveRecord::Migration[8.1]
  def change
    create_table :apps do |t|
      t.string :name, null: false
      t.string :slug, null: false
      t.jsonb :branding, null: false, default: {}
      t.jsonb :allowed_domains, null: false, default: []
      t.text :signing_public_key
      t.text :ai_instructions
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :apps, :slug, unique: true
  end
end
