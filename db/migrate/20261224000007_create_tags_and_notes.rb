class CreateTagsAndNotes < ActiveRecord::Migration[8.1]
  def change
    create_table :tags do |t|
      t.references :app, null: false, foreign_key: true
      t.string :name, null: false
      t.string :color, null: false, default: "#64748b"

      t.timestamps
    end

    add_index :tags, [ :app_id, :name ], unique: true

    create_table :conversation_tags do |t|
      t.references :app, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.references :tag, null: false, foreign_key: true

      t.timestamps
    end

    add_index :conversation_tags, [ :app_id, :conversation_id, :tag_id ],
              unique: true,
              name: "index_conv_tags_on_app_conv_tag"

    create_table :notes do |t|
      t.references :app, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.references :agent, null: false, foreign_key: true
      t.text :body, null: false

      t.timestamps
    end

    add_index :notes, [ :app_id, :conversation_id, :created_at ]
  end
end
