module Messages
  class CreateService
    MAX_BODY_LENGTH = 4_000

    class ValidationError < StandardError; end

    def initialize(conversation:, sender:, body:, client_message_id: nil)
      @conversation = conversation
      @sender = sender
      @body = body.to_s.strip
      @client_message_id = client_message_id.presence&.to_s&.truncate(128)
    end

    def call
      raise ValidationError, "Message body cannot be blank" if @body.blank?
      raise ValidationError, "Message body exceeds #{MAX_BODY_LENGTH} characters" if @body.length > MAX_BODY_LENGTH

      if @client_message_id.present?
        existing = Message.find_by(
          app_id: @conversation.app_id,
          conversation_id: @conversation.id,
          client_message_id: @client_message_id
        )
        return { message: existing, created: false } if existing
      end

      sender_type, sender_id = resolve_sender

      message = nil
      ActiveRecord::Base.transaction do
        message = Message.create!(
          app_id: @conversation.app_id,
          conversation: @conversation,
          sender_type: sender_type,
          sender_id: sender_id,
          body: @body,
          client_message_id: @client_message_id
        )
        conv_attrs = { last_message_at: message.created_at }
        if sender_type == "agent" && @conversation.first_response_at.nil?
          conv_attrs[:first_response_at] = message.created_at
        end
        @conversation.update!(conv_attrs)
      end

      broadcast_message(message)
      { message: message, created: true }
    rescue ActiveRecord::RecordNotUnique
      existing = Message.find_by!(
        app_id: @conversation.app_id,
        conversation_id: @conversation.id,
        client_message_id: @client_message_id
      )
      { message: existing, created: false }
    end

    private

    def resolve_sender
      case @sender
      when Contact
        [ "contact", @sender.id ]
      when Agent
        [ "agent", @sender.id ]
      when :bot
        [ "bot", nil ]
      when :system
        [ "system", nil ]
      else
        raise ValidationError, "Unsupported sender"
      end
    end

    def broadcast_message(message)
      ConversationChannel.broadcast_to(
        @conversation,
        {
          type: "message",
          message: {
            id: message.id,
            conversation_id: message.conversation_id,
            sender_type: message.sender_type,
            sender_id: message.sender_id,
            body: message.body,
            client_message_id: message.client_message_id,
            created_at: message.created_at.iso8601
          }
        }
      )
    end
  end
end
