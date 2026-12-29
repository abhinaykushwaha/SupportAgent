class Message < ApplicationRecord
  SENDER_TYPES = %w[contact agent bot system].freeze
  IMAGE_ATTACHMENT_TYPES = %w[
    image/png
    image/jpeg
    image/webp
  ].freeze
  ALLOWED_ATTACHMENT_TYPES = (IMAGE_ATTACHMENT_TYPES + %w[
    application/pdf
    text/plain
  ]).freeze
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
  scope :unread_by_agent, -> { where(sender_type: "contact", read_at: nil) }

  def image_attachment?(attachment)
    IMAGE_ATTACHMENT_TYPES.include?(attachment.content_type.to_s)
  end

  def serialized_attachments
    return [] unless attachments.attached?

    routes = Rails.application.routes.url_helpers
    attachments.map do |att|
      is_image = image_attachment?(att)
      {
        id: att.id,
        filename: att.filename.to_s,
        content_type: att.content_type,
        byte_size: att.byte_size,
        is_image: is_image,
        download_url: routes.api_v1_attachment_path(att.id),
        preview_url: is_image ? routes.rails_blob_path(att, disposition: "inline", only_path: true) : nil
      }
    end
  end

  def serialized_payload
    {
      id: id,
      conversation_id: conversation_id,
      sender_type: sender_type,
      sender_id: sender_id,
      body: body,
      client_message_id: client_message_id,
      read_at: read_at&.iso8601,
      created_at: created_at.iso8601,
      attachments: serialized_attachments
    }
  end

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
