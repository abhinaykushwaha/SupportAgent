class CreateContacts < ActiveRecord::Migration[8.1]
  def change
    create_table :contacts do |t|
      t.references :app, null: false, foreign_key: true
      t.string :external_user_id
      t.string :name
      t.string :email
      t.boolean :verified, null: false, default: false
      t.string :locale, null: false, default: "en"
      t.jsonb :metadata, null: false, default: {}

      t.timestamps
    end

    add_index :contacts, [ :app_id, :external_user_id ], unique: true, where: "external_user_id IS NOT NULL"
    add_index :contacts, [ :app_id, :email ]
  end
end
