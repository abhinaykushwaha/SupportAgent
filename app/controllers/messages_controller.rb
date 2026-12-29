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

    if result[:created]
      now = Time.current
      @conversation.messages.for_app(@conversation.app_id).unread_by_agent.update_all(read_at: now)
      AgentNotification.where(
        app_id: @conversation.app_id,
        agent_id: Current.agent.id,
        conversation_id: @conversation.id,
        read_at: nil
      ).update_all(read_at: now)
    end

    if result[:created] && %w[web_form email].include?(@conversation.channel)
      ConversationMailer.agent_reply(result[:message]).deliver_later
    end

    respond_to do |format|
      format.turbo_stream do
        contact = @conversation.contact
        contact_name = helpers.contact_display_name(contact)
        messages_count = @conversation.messages.for_app(@conversation.app_id).count
        presence = Conversations::PresenceTracker.state_for(@conversation)
        streams = []
        if result[:created]
          streams << turbo_stream.remove("messages_empty_state")
          streams << turbo_stream.remove("unread_messages_divider")
          streams << turbo_stream.append(
            "conversation_messages",
            partial: "conversations/message",
            locals: {
              msg: result[:message],
              contact_name: contact_name,
              contact_initials: helpers.contact_initials(contact),
              unread: false
            }
          )
        end
        streams << turbo_stream.replace(
          "conversation_header",
          partial: "conversations/header",
          locals: { conversation: @conversation, messages_count: messages_count, presence: presence, unread_count: 0 }
        )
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
          message: result[:message].serialized_payload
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
