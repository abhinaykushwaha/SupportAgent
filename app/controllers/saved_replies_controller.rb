class SavedRepliesController < ApplicationController
  def index
    authorize SavedReply
    @apps = policy_scope(App).order(:name)
    @saved_replies = policy_scope(SavedReply).includes(:app).order(:title)
  end

  def create
    app = policy_scope(App).find(params[:app_id])
    saved_reply = SavedReply.new(
      app: app,
      title: params[:title].to_s.strip,
      shortcut: params[:shortcut].to_s.strip.downcase,
      body: params[:body].to_s.strip
    )
    authorize saved_reply

    if saved_reply.save
      redirect_to saved_replies_path, notice: "Saved reply created."
    else
      redirect_to saved_replies_path, alert: saved_reply.errors.full_messages.to_sentence
    end
  end

  def destroy
    saved_reply = SavedReply.find_param!(params[:id])
    authorize saved_reply
    saved_reply.destroy!
    redirect_to saved_replies_path, notice: "Saved reply deleted."
  end
end
