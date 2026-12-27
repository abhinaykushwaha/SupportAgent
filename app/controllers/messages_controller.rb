class MessagesController < ApplicationController
  rate_limit to: 60, within: 1.minute, only: :create, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

  def create
    @conversation = Conversation.find_param!(params[:conversation_id])
    authorize @conversation, :update?

    result = Messages::CreateService.new(
      conversation: @conversation,
      sender: Current.agent,
      body: params[:body],
      client_message_id: params[:client_message_id]
    ).call

    if result[:created] && %w[web_form email].include?(@conversation.channel)
      ConversationMailer.agent_reply(result[:message]).deliver_later
    end

    respond_to do |format|
      format.turbo_stream do
        contact = @conversation.contact
        contact_name = helpers.contact_display_name(contact)
        messages_count = @conversation.messages.for_app(@conversation.app_id).count
        streams = []
        if result[:created]
          streams << turbo_stream.remove("messages_empty_state")
          streams << turbo_stream.append(
            "conversation_messages",
            partial: "conversations/message",
            locals: {
              msg: result[:message],
              contact_name: contact_name,
              contact_initials: helpers.contact_initials(contact)
            }
          )
        end
        streams << turbo_stream.update("conversation_message_count", html: "#{messages_count} #{'message'.pluralize(messages_count)}")
        streams << turbo_stream.replace(
          "conversation_reply_form",
          partial: "conversations/reply_form",
          locals: { conversation: @conversation, contact_name: contact_name }
        )
        streams << turbo_stream.replace(
          "toast-region",
          partial: "shared/turbo_toast",
          locals: { type: :notice, text: result[:created] ? "Reply sent." : "Reply already sent.", surface: "obsidian" }
        )
        render turbo_stream: streams
      end
      format.html { redirect_to conversation_path(@conversation) }
      format.json do
        render json: {
          deduplicated: !result[:created],
          message: {
            id: result[:message].id,
            conversation_id: result[:message].conversation_id,
            sender_type: result[:message].sender_type,
            sender_id: result[:message].sender_id,
            body: result[:message].body,
            client_message_id: result[:message].client_message_id,
            created_at: result[:message].created_at.iso8601
          }
        }, status: result[:created] ? :created : :ok
      end
    end
  rescue Messages::CreateService::ValidationError => e
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "toast-region",
          partial: "shared/turbo_toast",
          locals: { type: :alert, text: e.message, surface: "obsidian" }
        ), status: :unprocessable_entity
      end
      format.html { redirect_to conversation_path(@conversation), alert: e.message }
      format.json { render json: { error: e.message }, status: :unprocessable_entity }
    end
  end
end
