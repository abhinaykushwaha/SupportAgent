module Ai
  class BotResponderJob < ApplicationJob
    queue_as :default

    def perform(conversation_id)
      conversation = Conversation.find_by(id: conversation_id)
      return if conversation.nil?

      broadcast_typing(conversation, true)
      Ai::ReplyService.new.call(conversation)
    ensure
      broadcast_typing(conversation, false) if conversation
    end

    private

    def broadcast_typing(conversation, typing)
      return if typing && (conversation.bot_muted? || conversation.status != "bot")

      ConversationChannel.broadcast_to(
        conversation,
        {
          type: "typing",
          sender_type: "bot",
          sender_id: nil,
          typing: typing
        }
      )
    end
  end
end
