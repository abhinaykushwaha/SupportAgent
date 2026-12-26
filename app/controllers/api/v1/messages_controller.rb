module Api
  module V1
    class MessagesController < ActionController::API
      include WidgetAuthentication

      rate_limit to: 30, within: 1.minute, only: :create, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

      def index
        conversation = find_contact_conversation
        return render json: { conversation_id: nil, conversation_status: nil, messages: [] } if conversation.nil?

        scope = conversation.messages.for_app(Current.app.id).order(id: :asc)
        scope = scope.where("id > ?", params[:after_id].to_i) if params[:after_id].present?

        render json: {
          conversation_id: conversation.id,
          conversation_status: conversation.status,
          messages: scope.limit(100).map { |m| serialize_message(m) }
        }
      end

      def create
        conversation = find_or_create_contact_conversation
        if conversation.status == "resolved"
          render json: { error: "This conversation is closed. Please start a new chat." }, status: :unprocessable_entity
          return
        end

        result = Messages::CreateService.new(
          conversation: conversation,
          sender: Current.contact,
          body: params[:body],
          client_message_id: params[:client_message_id]
        ).call

        if result[:created] && conversation.status == "bot" && !conversation.bot_muted?
          Ai::BotResponderJob.perform_later(conversation.id)
        elsif result[:created] && conversation.status == "open"
          Notifications::DispatchService.notify_conversation!(
            conversation: conversation,
            kind: "new_message",
            title: "New reply on #{conversation.chat_number}",
            body: result[:message].body.truncate(120)
          )
        end

        status = result[:created] ? :created : :ok
        render json: {
          conversation_id: conversation.id,
          conversation_status: conversation.status,
          deduplicated: !result[:created],
          message: serialize_message(result[:message])
        }, status: status
      rescue Messages::CreateService::ValidationError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      private

      def find_contact_conversation
        if params[:conversation_id].present?
          Conversation.for_app(Current.app.id).find_by(id: params[:conversation_id], contact_id: Current.contact.id)
        else
          Conversation.for_app(Current.app.id).where(contact_id: Current.contact.id).order(id: :desc).first
        end
      end

      def find_or_create_contact_conversation
        find_contact_conversation || Conversation.create!(
          app: Current.app,
          contact: Current.contact,
          status: "bot",
          priority: "normal",
          channel: "widget",
          last_message_at: Time.current
        )
      end

      def serialize_message(message)
        {
          id: message.id,
          conversation_id: message.conversation_id,
          sender_type: message.sender_type,
          sender_id: message.sender_id,
          body: message.body,
          client_message_id: message.client_message_id,
          read_at: message.read_at&.iso8601,
          created_at: message.created_at.iso8601
        }
      end
    end
  end
end
