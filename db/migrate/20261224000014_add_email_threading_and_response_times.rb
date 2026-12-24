class AddEmailThreadingAndResponseTimes < ActiveRecord::Migration[8.1]
  def change
    add_column :conversations, :first_response_at, :datetime
    add_column :conversations, :email_thread_token, :string

    add_index :conversations, :email_thread_token, unique: true
    add_index :conversations, [ :app_id, :first_response_at ]
  end
end
