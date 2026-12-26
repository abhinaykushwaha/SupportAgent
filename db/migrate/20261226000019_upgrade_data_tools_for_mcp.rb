class UpgradeDataToolsForMcp < ActiveRecord::Migration[8.1]
  def change
    change_table :data_tools, bulk: true do |t|
      t.string :access_level, null: false, default: "user_verified"
      t.string :protocol, null: false, default: "rest_v1"
      t.jsonb :input_schema, null: false, default: {}
      t.string :endpoint_path
    end

    add_index :data_tools, %i[app_id access_level active], name: "index_data_tools_on_app_access_active"
  end
end
