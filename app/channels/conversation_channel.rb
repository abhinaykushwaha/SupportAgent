class ConversationChannel < ApplicationCable::Channel
  def subscribed
    @conversation = Conversation.find_by(id: params[:conversation_id])
    return reject unless authorized_for_conversation?(@conversation)

    stream_for @conversation

    if current_contact
      @presence_token = SecureRandom.hex(8)
      Conversations::PresenceTracker.touch(@conversation, @presence_token)
      broadcast_presence(@conversation)
    elsif current_agent
      transmit(presence_payload(@conversation))
    end
  end

  def unsubscribed
    return unless @conversation

    if current_contact && @presence_token.present?
      went_offline = Conversations::PresenceTracker.leave(@conversation, @presence_token)
      broadcast_presence(@conversation) if went_offline
    end
  end

  def heartbeat
    return unless @conversation

    if current_contact && @presence_token.present?
      went_online = Conversations::PresenceTracker.touch(@conversation, @presence_token)
      broadcast_presence(@conversation) if went_online
    elsif current_agent
      transmit(presence_payload(@conversation))
    end
  end

  def catch_up(data)
    return unless @conversation

    after_id = data["after_id"].to_i
    messages = @conversation.messages
                            .for_app(@conversation.app_id)
                            .with_attached_attachments
                            .where("id > ?", after_id)
                            .order(id: :asc)
                            .limit(100)

    transmit({
      type: "catch_up",
      messages: messages.map(&:serialized_payload)
    })
  end

  def typing(data)
    return unless @conversation

    ConversationChannel.broadcast_to(
      @conversation,
      {
        type: "typing",
        sender_type: current_agent ? "agent" : "contact",
        sender_id: current_agent ? current_agent.id : current_contact.id,
        typing: ActiveModel::Type::Boolean.new.cast(data["typing"])
      }
    )
  end

  def mark_read(data)
    return unless @conversation

    last_read_id = data["last_read_id"].to_i
    return if last_read_id <= 0

    target_sender_types = current_agent ? %w[contact] : %w[agent bot]
    now = Time.current

    @conversation.messages
                 .for_app(@conversation.app_id)
                 .where(sender_type: target_sender_types, read_at: nil)
                 .where("id <= ?", last_read_id)
                 .update_all(read_at: now)

    if current_agent
      AgentNotification.where(
        app_id: @conversation.app_id,
        agent_id: current_agent.id,
        conversation_id: @conversation.id,
        read_at: nil
      ).update_all(read_at: now)
    end

    ConversationChannel.broadcast_to(
      @conversation,
      {
        type: "read_receipt",
        reader_type: current_agent ? "agent" : "contact",
        last_read_id: last_read_id
      }
    )
  end

  private

  def presence_payload(conversation)
    info = Conversations::PresenceTracker.state_for(conversation)
    {
      type: "presence",
      role: "contact",
      state: info[:state],
      online: info[:online],
      contact_online: info[:contact_online],
      last_seen_at: info[:last_seen_at]&.iso8601
    }
  end

  def broadcast_presence(conversation)
    ConversationChannel.broadcast_to(conversation, presence_payload(conversation))
  end

  def authorized_for_conversation?(conversation)
    return false if conversation.nil?

    if current_agent
      ConversationPolicy.new(current_agent, conversation).show?
    elsif current_contact && current_app
      conversation.app_id == current_app.id && conversation.contact_id == current_contact.id
    else
      false
    end
  end
end
