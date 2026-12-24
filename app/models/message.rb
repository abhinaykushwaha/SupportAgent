class Message < ApplicationRecord
  SENDER_TYPES = %w[contact agent bot system].freeze
  ALLOWED_ATTACHMENT_TYPES = %w[
    image/png
    image/jpeg
    image/webp
    application/pdf
    text/plain
  ].freeze
  MAX_ATTACHMENT_SIZE = 10.megabytes

  belongs_to :app
  belongs_to :conversation
  has_many_attached :attachments

  validates :app_id, presence: true
  validates :sender_type, presence: true, inclusion: { in: SENDER_TYPES }
  validates :body, presence: true
  validates :client_message_id, uniqueness: { scope: [ :app_id, :conversation_id ] }, allow_nil: true
  validate :validate_attachments

  scope :for_app, ->(app_id) { where(app_id: app_id) }

  private

  def validate_attachments
    attachments.each do |attachment|
      unless ALLOWED_ATTACHMENT_TYPES.include?(attachment.content_type)
        errors.add(:attachments, "unsupported file type: #{attachment.content_type}")
      end

      if attachment.byte_size > MAX_ATTACHMENT_SIZE
        errors.add(:attachments, "file exceeds maximum size of 10 MB")
      end
    end
  end
end
