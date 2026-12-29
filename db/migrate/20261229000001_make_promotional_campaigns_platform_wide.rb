class MakePromotionalCampaignsPlatformWide < ActiveRecord::Migration[8.1]
  def up
    change_column_null :promotional_campaigns, :app_id, true
    execute "UPDATE promotional_campaigns SET app_id = NULL"
  end

  def down
    change_column_null :promotional_campaigns, :app_id, true
  end
end
