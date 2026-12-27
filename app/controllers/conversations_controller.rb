class ConversationsController < ApplicationController
  def index
    authorize Conversation
    @apps = policy_scope(App).order(:name)
    base_scope = policy_scope(Conversation)

    counts_row = base_scope.pick(
      Arel.sql("COUNT(*)"),
      Arel.sql("COUNT(*) FILTER (WHERE assigned_agent_id IS NULL AND status <> 'resolved')"),
      Arel.sql("COUNT(*) FILTER (WHERE assigned_agent_id = #{ActiveRecord::Base.connection.quote(Current.agent.id)} AND status <> 'resolved')"),
      Arel.sql("COUNT(*) FILTER (WHERE priority IN ('high', 'critical') AND status <> 'resolved')"),
      Arel.sql("COUNT(*) FILTER (WHERE status = 'bot')"),
      Arel.sql("COUNT(*) FILTER (WHERE status = 'resolved')")
    )

    @queue_counts = {
      all: counts_row[0].to_i,
      unassigned: counts_row[1].to_i,
      mine: counts_row[2].to_i,
      urgent: counts_row[3].to_i,
      bot: counts_row[4].to_i,
      resolved: counts_row[5].to_i
    }

    scope = base_scope.includes(:app, :contact, :assigned_agent, :tags)

    case params[:queue]
    when "unassigned"
      scope = scope.where(assigned_agent_id: nil).where.not(status: "resolved")
    when "mine"
      scope = scope.where(assigned_agent_id: Current.agent.id).where.not(status: "resolved")
    when "urgent"
      scope = scope.where(priority: %w[high critical]).where.not(status: "resolved")
    when "bot"
      scope = scope.where(status: "bot")
    when "resolved"
      scope = scope.where(status: "resolved")
    end

    scope = scope.where(app_id: params[:app_id]) if params[:app_id].present?
    scope = scope.where(status: params[:status]) if Conversation::STATUSES.include?(params[:status])
    scope = scope.where(priority: params[:priority]) if Conversation::PRIORITIES.include?(params[:priority])
    scope = scope.where(assigned_agent_id: params[:assigned_agent_id]) if params[:assigned_agent_id].present?

    if params[:tag_id].present?
      scope = scope.joins(:conversation_tags).where(conversation_tags: { tag_id: params[:tag_id] })
    end

    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip)}%"
      scope = scope.left_joins(:contact, :messages)
                   .where("conversations.subject ILIKE :q OR contacts.name ILIKE :q OR contacts.email ILIKE :q OR messages.body ILIKE :q", q: term)
                   .distinct
    end

    @conversations, @pagination = paginate(
      scope.order(last_message_at: :desc, id: :desc),
      per_page: 25,
      per_page_options: [ 10, 25, 50, 100 ]
    )
  end

  def show
    @conversation = Conversation.find_param!(params[:id])
    authorize @conversation

    @messages = @conversation.messages.for_app(@conversation.app_id).with_attached_attachments.order(id: :asc)
    @notes = @conversation.notes.for_app(@conversation.app_id).includes(:agent).order(created_at: :asc)
    @contact_conversation_count = Conversation.for_app(@conversation.app_id).where(contact_id: @conversation.contact_id).count
    @saved_replies = SavedReply.for_app(@conversation.app_id).order(:title)
    @app_tags = Tag.for_app(@conversation.app_id).order(:name)
    @assignable_agents = assignable_agents_for(@conversation)

    AuditLog.create!(
      app_id: @conversation.app_id,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "conversation.viewed",
      target_type: "Conversation",
      target_id: @conversation.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )
  end

  def update
    @conversation = Conversation.find_param!(params[:id])
    authorize @conversation

    attrs = {}
    if params[:status].present? && Conversation::STATUSES.include?(params[:status])
      attrs[:status] = params[:status]
      attrs[:resolved_at] = params[:status] == "resolved" ? Time.current : nil
    end

    if params[:priority].present? && Conversation::PRIORITIES.include?(params[:priority])
      attrs[:priority] = params[:priority]
    end

    if params.key?(:assigned_agent_id)
      if params[:assigned_agent_id].blank?
        attrs[:assigned_agent_id] = nil
      else
        assignee = Agent.find_by(id: params[:assigned_agent_id], active: true)
        if assignee && (assignee.admin? || assignee.app_memberships.exists?(app_id: @conversation.app_id))
          attrs[:assigned_agent_id] = assignee.id
        end
      end
    end

    @conversation.update!(attrs) if attrs.any?

    AuditLog.create!(
      app_id: @conversation.app_id,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "conversation.updated",
      target_type: "Conversation",
      target_id: @conversation.id,
      metadata: attrs.transform_values(&:to_s),
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    respond_to do |format|
      format.turbo_stream do
        messages_count = @conversation.messages.for_app(@conversation.app_id).count
        assignable_agents = assignable_agents_for(@conversation)
        render turbo_stream: [
          turbo_stream.replace("conversation_header", partial: "conversations/header", locals: { conversation: @conversation, messages_count: messages_count }),
          turbo_stream.replace("conversation_controls", partial: "conversations/controls", locals: { conversation: @conversation, assignable_agents: assignable_agents }),
          turbo_stream.replace("toast-region", partial: "shared/turbo_toast", locals: { type: :notice, text: "Conversation updated.", surface: "obsidian" })
        ]
      end
      format.html { redirect_to conversation_path(@conversation), notice: "Conversation updated." }
    end
  end

  private

  def assignable_agents_for(conversation)
    Agent.where(active: true)
         .left_joins(:app_memberships)
         .where("agents.role = 'admin' OR app_memberships.app_id = ?", conversation.app_id)
         .distinct
         .order(:name)
  end
end
