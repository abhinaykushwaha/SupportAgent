class ConversationTag < ApplicationRecord
  belongs_to :app
  belongs_to :conversation
  belongs_to :tag

  validates :app_id, presence: true
  validates :tag_id, uniqueness: { scope: [ :app_id, :conversation_id ] }

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
