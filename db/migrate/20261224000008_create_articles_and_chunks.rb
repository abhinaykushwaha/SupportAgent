class CreateArticlesAndChunks < ActiveRecord::Migration[8.1]
  def change
    create_table :articles do |t|
      t.references :app, null: false, foreign_key: true
      t.references :author, foreign_key: { to_table: :agents }
      t.string :title, null: false
      t.string :slug, null: false
      t.string :locale, null: false, default: "en"
      t.text :body, null: false
      t.string :status, null: false, default: "draft"
      t.datetime :published_at

      t.timestamps
    end

    add_index :articles, [ :app_id, :locale, :slug ], unique: true
    add_index :articles, [ :app_id, :status, :locale ]

    create_table :chunks do |t|
      t.references :app, null: false, foreign_key: true
      t.references :article, null: false, foreign_key: true
      t.integer :chunk_index, null: false
      t.text :content, null: false
      t.vector :embedding, limit: 384

      t.timestamps
    end

    add_index :chunks, [ :app_id, :article_id, :chunk_index ], unique: true
  end
end
