module Api
  module V1
    class ConversationsController < ActionController::API
      include WidgetAuthentication

      rate_limit to: 20, within: 1.minute, only: :create, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

      def index
        conversations = Conversation.for_app(Current.app.id)
                                    .where(contact_id: Current.contact.id)
                                    .order(last_message_at: :desc, id: :desc)
                                    .limit(30)

        render json: {
          conversations: conversations.map { |c| serialize_conversation(c) }
        }
      end

      def create
        conversation = Conversation.create!(
          app: Current.app,
          contact: Current.contact,
          status: "bot",
          priority: "normal",
          channel: "widget",
          subject: params[:subject].to_s.strip.presence&.truncate(120),
          last_message_at: Time.current
        )

        render json: {
          conversation: serialize_conversation(conversation)
        }, status: :created
      end

      private

      def serialize_conversation(conv)
        last_msg = conv.messages.order(id: :desc).first
        {
          id: conv.id,
          chat_number: conv.chat_number,
          status: conv.status,
          resolved: conv.status == "resolved",
          subject: conv.subject.presence || last_msg&.body&.truncate(48) || "Chat #{conv.chat_number}",
          last_message_at: (conv.last_message_at || conv.updated_at).iso8601
        }
      end
    end
  end
end
