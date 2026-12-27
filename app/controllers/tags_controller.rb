class TagsController < ApplicationController
  def create
    @conversation = Conversation.find_param!(params[:conversation_id])
    authorize @conversation, :update?

    name = params[:name].to_s.strip.downcase
    tag = nil
    created_link = false
    if name.present?
      tag = Tag.find_or_create_by!(app_id: @conversation.app_id, name: name)
      link = ConversationTag.find_or_initialize_by(
        app_id: @conversation.app_id,
        conversation: @conversation,
        tag: tag
      )
      created_link = link.new_record?
      link.save! if created_link
    end

    respond_to do |format|
      format.turbo_stream do
        streams = []
        if tag && created_link
          streams << turbo_stream.remove("tags_empty_state")
          streams << turbo_stream.append(
            "conversation_tags",
            partial: "conversations/tag",
            locals: { conversation: @conversation, tag: tag }
          )
        end
        streams << turbo_stream.replace(
          "conversation_tags_form",
          partial: "conversations/tags_form",
          locals: { conversation: @conversation }
        )
        toast_text = if tag.nil?
          "Enter a tag name."
        elsif created_link
          "Tag added."
        else
          "Tag already added."
        end
        streams << turbo_stream.replace(
          "toast-region",
          partial: "shared/turbo_toast",
          locals: { type: tag ? :notice : :alert, text: toast_text, surface: "obsidian" }
        )
        render turbo_stream: streams
      end
      format.html { redirect_to conversation_path(@conversation), notice: "Tag added." }
    end
  end

  def destroy
    @conversation = Conversation.find_param!(params[:conversation_id])
    authorize @conversation, :update?

    tag = Tag.for_app(@conversation.app_id).find_by(id: params[:id])
    @conversation.conversation_tags.for_app(@conversation.app_id).where(tag_id: params[:id]).destroy_all
    remaining = @conversation.conversation_tags.for_app(@conversation.app_id).count

    respond_to do |format|
      format.turbo_stream do
        streams = [ turbo_stream.remove(tag ? ActionView::RecordIdentifier.dom_id(tag) : "tag_#{params[:id]}") ]
        if remaining.zero?
          streams << turbo_stream.append("conversation_tags", partial: "conversations/tags_empty")
        end
        streams << turbo_stream.replace(
          "toast-region",
          partial: "shared/turbo_toast",
          locals: { type: :notice, text: "Tag removed.", surface: "obsidian" }
        )
        render turbo_stream: streams
      end
      format.html { redirect_to conversation_path(@conversation), notice: "Tag removed." }
    end
  end
end
