class Chunk < ApplicationRecord
  belongs_to :app
  belongs_to :article

  has_neighbors :embedding

  validates :app_id, presence: true
  validates :chunk_index, presence: true, uniqueness: { scope: [ :app_id, :article_id ] }
  validates :content, presence: true

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
