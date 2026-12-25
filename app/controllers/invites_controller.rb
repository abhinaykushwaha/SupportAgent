class InvitesController < ApplicationController
  skip_before_action :require_authenticated_agent, only: %i[accept complete]
  rate_limit to: 10, within: 5.minutes, only: %i[create complete]

  def new
    authorize AgentInvite
    @invite = AgentInvite.new
    @apps = policy_scope(App)
  end

  def create
    authorize AgentInvite
    app = params[:app_id].present? ? policy_scope(App).find(params[:app_id]) : nil

    if app&.active_plan && app.agents.count >= app.active_plan.max_agents
      @apps = policy_scope(App)
      flash.now[:alert] = "Agent limit reached for #{app.name}'s #{app.active_plan.name} plan (#{app.active_plan.max_agents} max)."
      render :new, status: :unprocessable_entity
      return
    end

    @invite, raw_token = AgentInvite.issue(
      email: params[:email],
      role: params[:role].presence || "agent",
      invited_by: Current.agent,
      app: app
    )

    AuditLog.create!(
      app: app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "agent.invited",
      target_type: "AgentInvite",
      target_id: @invite.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    redirect_to new_invite_path, notice: "Invite created. Share token securely: #{accept_invite_url(token: raw_token)}"
  rescue ActiveRecord::RecordInvalid => e
    @apps = policy_scope(App)
    flash.now[:alert] = e.message
    render :new, status: :unprocessable_entity
  end

  def accept
    @invite = AgentInvite.find_pending_by_token(params[:token])
    if @invite.nil?
      redirect_to new_session_path, alert: "Invite link is invalid or expired."
    end
  end

  def complete
    @invite = AgentInvite.find_pending_by_token(params[:token])
    if @invite.nil?
      redirect_to new_session_path, alert: "Invite link is invalid or expired."
      return
    end

    agent = @invite.accept!(name: params[:name], password: params[:password])
    AuditLog.create!(
      app: @invite.app,
      actor_type: "Agent",
      actor_id: agent.id,
      action: "agent.invite_accepted",
      target_type: "AgentInvite",
      target_id: @invite.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    redirect_to new_session_path, notice: "Account created. Please sign in and set up 2FA."
  rescue ActiveRecord::RecordInvalid => e
    flash.now[:alert] = e.message
    render :accept, status: :unprocessable_entity
  end
end
