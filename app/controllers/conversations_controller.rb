class ConversationsController < ApplicationController
  def index
    authorize Conversation
    @apps = policy_scope(App).order(:name)
    base_scope = policy_scope(Conversation)

    @queue_counts = {
      all: base_scope.count,
      unassigned: base_scope.where(assigned_agent_id: nil).where.not(status: "resolved").count,
      mine: base_scope.where(assigned_agent_id: Current.agent.id).where.not(status: "resolved").count,
      urgent: base_scope.where(priority: %w[high critical]).where.not(status: "resolved").count,
      bot: base_scope.where(status: "bot").count,
      resolved: base_scope.where(status: "resolved").count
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

    @page = [ params[:page].to_i, 1 ].max
    per_page = 50
    @conversations = scope.order(last_message_at: :desc, id: :desc).limit(per_page).offset((@page - 1) * per_page)
  end

  def show
    @conversation = Conversation.find(params[:id])
    authorize @conversation

    @messages = @conversation.messages.for_app(@conversation.app_id).order(id: :asc)
    @notes = @conversation.notes.for_app(@conversation.app_id).includes(:agent).order(created_at: :asc)
    @saved_replies = SavedReply.for_app(@conversation.app_id).order(:title)
    @app_tags = Tag.for_app(@conversation.app_id).order(:name)
    @assignable_agents = Agent.where(active: true)
                              .left_joins(:app_memberships)
                              .where("agents.role = 'admin' OR app_memberships.app_id = ?", @conversation.app_id)
                              .distinct
                              .order(:name)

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
    @conversation = Conversation.find(params[:id])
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

    redirect_to conversation_path(@conversation), notice: "Conversation updated."
  end
end
