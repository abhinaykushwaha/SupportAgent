class CreateDataToolsAndAppApiFields < ActiveRecord::Migration[8.1]
  def change
    add_column :apps, :data_api_base_url, :string
    add_column :apps, :data_api_private_key_pem, :text
    add_column :apps, :data_api_public_key_pem, :text

    create_table :data_tools do |t|
      t.references :app, null: false, foreign_key: true
      t.string :name, null: false
      t.string :description
      t.jsonb :allowed_fields, null: false, default: []
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :data_tools, [ :app_id, :name ], unique: true
  end
end
