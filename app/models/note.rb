class Note < ApplicationRecord
  belongs_to :app
  belongs_to :conversation
  belongs_to :agent

  validates :app_id, presence: true
  validates :body, presence: true

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
