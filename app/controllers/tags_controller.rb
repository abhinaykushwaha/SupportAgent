class TagsController < ApplicationController
  def create
    @conversation = Conversation.find_param!(params[:conversation_id])
    authorize @conversation, :update?

    name = params[:name].to_s.strip.downcase
    if name.present?
      tag = Tag.find_or_create_by!(app_id: @conversation.app_id, name: name)
      ConversationTag.find_or_create_by!(
        app_id: @conversation.app_id,
        conversation: @conversation,
        tag: tag
      )
    end

    redirect_to conversation_path(@conversation), notice: "Tag added."
  end

  def destroy
    @conversation = Conversation.find_param!(params[:conversation_id])
    authorize @conversation, :update?

    @conversation.conversation_tags.for_app(@conversation.app_id).where(tag_id: params[:id]).destroy_all
    redirect_to conversation_path(@conversation), notice: "Tag removed."
  end
end
