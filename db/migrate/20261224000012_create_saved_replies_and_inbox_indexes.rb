class CreateSavedRepliesAndInboxIndexes < ActiveRecord::Migration[8.1]
  def change
    create_table :saved_replies do |t|
      t.references :app, null: false, foreign_key: true
      t.string :title, null: false
      t.string :shortcut, null: false
      t.text :body, null: false

      t.timestamps
    end

    add_index :saved_replies, [ :app_id, :shortcut ], unique: true
    add_index :conversations, [ :app_id, :status, :last_message_at ], name: "index_conversations_inbox_queue"
  end
end
