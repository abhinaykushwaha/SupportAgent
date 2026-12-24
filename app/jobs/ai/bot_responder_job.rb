module Ai
  class BotResponderJob < ApplicationJob
    queue_as :default

    def perform(conversation_id)
      conversation = Conversation.find_by(id: conversation_id)
      return if conversation.nil?

      Ai::ReplyService.new.call(conversation)
    end
  end
end
