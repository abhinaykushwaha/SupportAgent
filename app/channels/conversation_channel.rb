class ConversationChannel < ApplicationCable::Channel
  def subscribed
    @conversation = Conversation.find_by(id: params[:conversation_id])
    return reject unless authorized_for_conversation?(@conversation)

    stream_for @conversation
  end

  def catch_up(data)
    return unless @conversation

    after_id = data["after_id"].to_i
    messages = @conversation.messages
                            .for_app(@conversation.app_id)
                            .where("id > ?", after_id)
                            .order(id: :asc)
                            .limit(100)

    transmit({
      type: "catch_up",
      messages: messages.map do |m|
        {
          id: m.id,
          conversation_id: m.conversation_id,
          sender_type: m.sender_type,
          sender_id: m.sender_id,
          body: m.body,
          client_message_id: m.client_message_id,
          created_at: m.created_at.iso8601
        }
      end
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
    @conversation.messages
                 .for_app(@conversation.app_id)
                 .where(sender_type: target_sender_types, read_at: nil)
                 .where("id <= ?", last_read_id)
                 .update_all(read_at: Time.current)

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
