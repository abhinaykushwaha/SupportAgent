require "securerandom"

module Attachments
  class UploadService
    EXTENSION_MAP = {
      "image/png" => ".png",
      "image/jpeg" => ".jpg",
      "image/webp" => ".webp",
      "application/pdf" => ".pdf",
      "text/plain" => ".txt"
    }.freeze

    class UploadError < StandardError; end

    def initialize(conversation:, contact:, file:, body: nil, client_message_id: nil)
      @conversation = conversation
      @contact = contact
      @file = file
      @body = body.presence || "[Attachment]"
      @client_message_id = client_message_id
    end

    def call
      raise UploadError, "No file provided" if @file.nil?

      content_type = @file.content_type.to_s
      unless Message::ALLOWED_ATTACHMENT_TYPES.include?(content_type)
        raise UploadError, "Unsupported file type"
      end

      if @file.size.to_i > Message::MAX_ATTACHMENT_SIZE
        raise UploadError, "File exceeds 10 MB limit"
      end

      safe_filename = "#{SecureRandom.uuid}#{EXTENSION_MAP.fetch(content_type, '')}"

      result = Messages::CreateService.new(
        conversation: @conversation,
        sender: @contact,
        body: @body,
        client_message_id: @client_message_id,
        broadcast: false
      ).call

      message = result[:message]
      message.attachments.attach(
        io: @file.tempfile,
        filename: safe_filename,
        content_type: content_type
      )
      message.attachments.reload

      ConversationChannel.broadcast_to(
        @conversation,
        {
          type: "message",
          message: message.serialized_payload
        }
      )

      message
    rescue ActiveRecord::RecordInvalid => e
      raise UploadError, e.message
    end
  end
end
