class AddFeatureFlagsToAppsAndAgents < ActiveRecord::Migration[8.1]
  def change
    add_column :apps, :feature_flags, :jsonb, default: {}, null: false
    add_column :agents, :feature_flags, :jsonb, default: {}, null: false
  end
end
