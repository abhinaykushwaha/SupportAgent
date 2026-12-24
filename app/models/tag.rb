class Tag < ApplicationRecord
  belongs_to :app
  has_many :conversation_tags, dependent: :destroy
  has_many :conversations, through: :conversation_tags

  validates :app_id, presence: true
  validates :name, presence: true, uniqueness: { scope: :app_id }

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
