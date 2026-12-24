class Message < ApplicationRecord
  SENDER_TYPES = %w[contact agent bot system].freeze

  belongs_to :app
  belongs_to :conversation

  validates :app_id, presence: true
  validates :sender_type, presence: true, inclusion: { in: SENDER_TYPES }
  validates :body, presence: true
  validates :client_message_id, uniqueness: { scope: [ :app_id, :conversation_id ] }, allow_nil: true

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
