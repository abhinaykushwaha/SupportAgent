class AddPublicUidToCoreModels < ActiveRecord::Migration[8.1]
  TABLES = {
    "apps" => "app",
    "conversations" => "conv",
    "articles" => "art",
    "saved_replies" => "sr",
    "agent_notifications" => "ntf"
  }.freeze

  def up
    TABLES.each do |table, prefix|
      add_column table, :public_uid, :string
      execute <<~SQL.squish
        UPDATE #{table}
        SET public_uid = '#{prefix}_' || substr(md5(random()::text || id::text), 1, 12)
        WHERE public_uid IS NULL
      SQL
      change_column_null table, :public_uid, false
      add_index table, :public_uid, unique: true
    end
  end

  def down
    TABLES.each_key do |table|
      remove_index table, :public_uid
      remove_column table, :public_uid
    end
  end
end
