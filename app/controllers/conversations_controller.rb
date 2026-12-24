class ConversationsController < ApplicationController
  def index
    authorize Conversation
    @conversations = policy_scope(Conversation).order(last_message_at: :desc, id: :desc).limit(50)
  end

  def show
    @conversation = Conversation.find(params[:id])
    authorize @conversation
  end
end
