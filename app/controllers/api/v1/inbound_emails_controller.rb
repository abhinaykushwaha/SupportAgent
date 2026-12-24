require "openssl"

module Api
  module V1
    class InboundEmailsController < ActionController::API
      rate_limit to: 60, within: 1.minute, only: :create, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

      def create
        unless valid_webhook_signature?
          return render json: { error: "Invalid signature" }, status: :unauthorized
        end

        token = extract_thread_token(params[:recipient])
        conversation = Conversation.find_by(email_thread_token: token)
        return render json: { error: "Thread not found" }, status: :not_found if conversation.nil?

        sender_email = params[:sender].to_s.strip.downcase
        expected_email = conversation.contact.email.to_s.strip.downcase

        if expected_email.blank? || sender_email != expected_email
          AuditLog.create!(
            app_id: conversation.app_id,
            actor_type: "System",
            action: "inbound_email.forged_sender_rejected",
            target_type: "Conversation",
            target_id: conversation.id,
            created_at: Time.current
          )
          return render json: { error: "Sender does not match conversation contact" }, status: :forbidden
        end

        result = Messages::CreateService.new(
          conversation: conversation,
          sender: conversation.contact,
          body: params[:body].to_s,
          client_message_id: params[:message_id].presence
        ).call

        render json: { ok: true, message_id: result[:message].id }, status: result[:created] ? :created : :ok
      rescue Messages::CreateService::ValidationError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      private

      def valid_webhook_signature?
        secret = ENV["INBOUND_EMAIL_WEBHOOK_SECRET"].to_s
        return false if secret.blank?

        provided = request.headers["X-Webhook-Signature"].to_s
        raw_body = request.raw_post
        expected = OpenSSL::HMAC.hexdigest("SHA256", secret, raw_body)

        provided.present? && ActiveSupport::SecurityUtils.secure_compare(provided, expected)
      end

      def extract_thread_token(recipient)
        match = recipient.to_s.match(/support\+([a-f0-9]+)@/i)
        match ? match[1] : nil
      end
    end
  end
end
