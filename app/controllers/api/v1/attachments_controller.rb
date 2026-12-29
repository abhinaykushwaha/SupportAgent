module Api
  module V1
    class AttachmentsController < ActionController::Base
      protect_from_forgery with: :null_session

      before_action :authenticate_widget_or_agent
      rate_limit to: 15, within: 1.minute, only: :create, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

      def create
        return render json: { error: "Unauthorized" }, status: :unauthorized unless Current.contact && Current.app

        conversation = find_or_create_contact_conversation
        message = Attachments::UploadService.new(
          conversation: conversation,
          contact: Current.contact,
          file: params[:file],
          body: params[:body],
          client_message_id: params[:client_message_id]
        ).call

        attachment = message.attachments.last
        is_image = Message::IMAGE_ATTACHMENT_TYPES.include?(attachment.content_type)

        if conversation.status == "open"
          Notifications::DispatchService.notify_conversation!(
            conversation: conversation,
            kind: "new_message",
            title: "New attachment on #{conversation.chat_number}",
            body: message.body == "[Attachment]" ? "Sent an attachment (#{attachment.content_type})" : message.body.truncate(120)
          )
        end

        render json: {
          message_id: message.id,
          conversation_id: conversation.id,
          conversation_status: conversation.status,
          message: message.serialized_payload,
          attachment: {
            id: attachment.id,
            filename: attachment.filename.to_s,
            content_type: attachment.content_type,
            byte_size: attachment.byte_size,
            is_image: is_image,
            download_url: api_v1_attachment_path(attachment.id),
            preview_url: is_image ? rails_blob_path(attachment, disposition: "inline", only_path: true) : nil
          }
        }, status: :created
      rescue Attachments::UploadService::UploadError, Messages::CreateService::ValidationError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def show
        attachment = ActiveStorage::Attachment.find_by(id: params[:id], record_type: "Message")
        return render json: { error: "Not found" }, status: :not_found if attachment.nil?

        message = attachment.record
        conversation = message.conversation

        unless authorized_to_download?(conversation)
          return render json: { error: "Forbidden" }, status: :forbidden
        end

        allow_inline = ActiveModel::Type::Boolean.new.cast(params[:inline]) &&
                       Message::IMAGE_ATTACHMENT_TYPES.include?(attachment.content_type)
        disposition = allow_inline ? "inline" : "attachment"

        redirect_to rails_blob_url(attachment, disposition: disposition, expires_in: 5.minutes), allow_other_host: true
      end

      private

      def authenticate_widget_or_agent
        bearer = request.headers["Authorization"]&.delete_prefix("Bearer ")&.strip
        if bearer.present?
          widget_session = WidgetSession.find_active_by_token(bearer)
          if widget_session&.app&.active?
            Current.widget_session = widget_session
            Current.app = widget_session.app
            Current.contact = widget_session.contact
            return
          end
        end

        raw_agent_token = cookies.signed[:agent_session_token]
        agent_session = AgentSession.find_active_by_token(raw_agent_token)
        if agent_session&.agent&.active? && (!agent_session.agent.otp_required_for_login? || agent_session.otp_verified?)
          Current.agent_session = agent_session
          Current.agent = agent_session.agent
          return
        end

        render json: { error: "Unauthorized" }, status: :unauthorized
      end

      def authorized_to_download?(conversation)
        if Current.contact && Current.app
          conversation.app_id == Current.app.id && conversation.contact_id == Current.contact.id
        elsif Current.agent
          ConversationPolicy.new(Current.agent, conversation).show?
        else
          false
        end
      end

      def find_or_create_contact_conversation
        if params[:conversation_id].present?
          conv = Conversation.for_app(Current.app.id).find_by(id: params[:conversation_id], contact_id: Current.contact.id)
          raise Attachments::UploadService::UploadError, "This conversation is closed." if conv&.status == "resolved"
          return conv if conv
        end

        Conversation.for_app(Current.app.id).where(contact_id: Current.contact.id).order(id: :desc).first ||
          Conversation.create!(
            app: Current.app,
            contact: Current.contact,
            status: "bot",
            priority: "normal",
            channel: "widget",
            last_message_at: Time.current
          )
      end
    end
  end
end
