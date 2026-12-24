class CreateMessages < ActiveRecord::Migration[8.1]
  def change
    create_table :messages do |t|
      t.references :app, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.string :sender_type, null: false
      t.bigint :sender_id
      t.text :body, null: false
      t.string :client_message_id
      t.datetime :read_at

      t.timestamps
    end

    add_index :messages, [ :app_id, :conversation_id, :client_message_id ],
              unique: true,
              where: "client_message_id IS NOT NULL",
              name: "index_messages_on_app_conv_client_msg_id"
    add_index :messages, [ :app_id, :conversation_id, :created_at ]
  end
end
