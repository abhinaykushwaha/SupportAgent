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
                                    .to_a

        conv_ids = conversations.map(&:id)
        unread_counts = if conv_ids.any?
          Message.for_app(Current.app.id)
                 .where(conversation_id: conv_ids, sender_type: %w[agent bot], read_at: nil)
                 .group(:conversation_id)
                 .count
        else
          {}
        end

        render json: {
          conversations: conversations.map { |c| serialize_conversation(c, unread_count: unread_counts[c.id].to_i) },
          total_unread: unread_counts.values.sum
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
          conversation: serialize_conversation(conversation, unread_count: 0)
        }, status: :created
      end

      def mark_read
        conversation = Conversation.for_app(Current.app.id)
                                   .find_by(id: params[:id], contact_id: Current.contact.id)
        return render json: { error: "Not found" }, status: :not_found if conversation.nil?

        scope = conversation.messages
                            .for_app(Current.app.id)
                            .where(sender_type: %w[agent bot], read_at: nil)

        last_read_id = params[:last_read_id].to_i
        scope = scope.where("id <= ?", last_read_id) if last_read_id.positive?
        scope.update_all(read_at: Time.current)

        remaining_for_conv = conversation.messages
                                         .for_app(Current.app.id)
                                         .where(sender_type: %w[agent bot], read_at: nil)
                                         .count

        total_unread = Message.for_app(Current.app.id)
                              .joins(:conversation)
                              .where(conversations: { app_id: Current.app.id, contact_id: Current.contact.id })
                              .where(sender_type: %w[agent bot], read_at: nil)
                              .count

        ConversationChannel.broadcast_to(
          conversation,
          {
            type: "read_receipt",
            reader_type: "contact",
            last_read_id: last_read_id.positive? ? last_read_id : (conversation.messages.maximum(:id) || 0)
          }
        )

        render json: {
          conversation_id: conversation.id,
          unread_count: remaining_for_conv,
          total_unread: total_unread
        }
      end

      private

      def serialize_conversation(conv, unread_count: 0)
        last_msg = conv.messages.with_attached_attachments.order(id: :desc).first
        preview = if last_msg&.attachments&.attached? && last_msg.body.to_s.strip == "[Attachment]"
          "Sent an attachment"
        else
          last_msg&.body&.truncate(48)
        end

        {
          id: conv.id,
          chat_number: conv.chat_number,
          status: conv.status,
          resolved: conv.status == "resolved",
          unread_count: unread_count,
          subject: conv.subject.presence || preview || "Chat #{conv.chat_number}",
          last_message_at: (conv.last_message_at || conv.updated_at).iso8601
        }
      end
    end
  end
end
