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
      notes_count = @conversation.notes.for_app(@conversation.app_id).count

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.remove("notes_empty_state"),
            turbo_stream.append("conversation_notes", partial: "conversations/note", locals: { note: note }),
            turbo_stream.update("notes_count", html: notes_count.to_s),
            turbo_stream.replace("conversation_notes_form", partial: "conversations/notes_form", locals: { conversation: @conversation }),
            turbo_stream.replace("toast-region", partial: "shared/turbo_toast", locals: { type: :notice, text: "Private note added.", surface: "obsidian" })
          ]
        end
        format.html { redirect_to conversation_path(@conversation), notice: "Private note added." }
      end
    else
      message = note.errors.full_messages.to_sentence
      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: turbo_stream.replace(
            "toast-region",
            partial: "shared/turbo_toast",
            locals: { type: :alert, text: message, surface: "obsidian" }
          ), status: :unprocessable_entity
        end
        format.html { redirect_to conversation_path(@conversation), alert: message }
      end
    end
  end
end
