class NotesController < ApplicationController
  def create
    @conversation = Conversation.find_param!(params[:conversation_id])
    note = @conversation.notes.build(
      app_id: @conversation.app_id,
      agent: Current.agent,
      body: params[:body].to_s.strip
    )
    authorize note

    if note.save
      AuditLog.create!(
        app_id: @conversation.app_id,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "note.created",
        target_type: "Conversation",
        target_id: @conversation.id,
        ip_address: request.remote_ip,
        created_at: Time.current
      )
      redirect_to conversation_path(@conversation), notice: "Private note added."
    else
      redirect_to conversation_path(@conversation), alert: note.errors.full_messages.to_sentence
    end
  end
end
