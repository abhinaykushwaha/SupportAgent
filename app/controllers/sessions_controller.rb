class SessionsController < ApplicationController
  skip_before_action :require_authenticated_agent, only: %i[new create]
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_session_path, alert: "Too many login attempts. Try again later." }

  def new
  end

  def create
    agent = Agent.authenticate_by(email: params[:email].to_s.strip.downcase, password: params[:password])

    if agent&.active?
      if agent.apps.any? && agent.apps.approved.none?
        flash.now[:alert] = "Your app registration is pending Platform Admin approval or is inactive."
        render :new, status: :forbidden
        return
      end

      start_agent_session(agent, otp_verified: false)
      AuditLog.create!(
        actor_type: "Agent",
        actor_id: agent.id,
        action: "agent.login",
        ip_address: request.remote_ip,
        created_at: Time.current
      )

      if agent.otp_required_for_login?
        redirect_to new_two_factor_path
      else
        redirect_to new_two_factor_path, notice: "Please set up 2FA for your account."
      end
    else
      flash.now[:alert] = "Invalid email or password."
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    if Current.agent
      AuditLog.create!(
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "agent.logout",
        ip_address: request.remote_ip,
        created_at: Time.current
      )
    end
    terminate_agent_session
    redirect_to new_session_path, notice: "Signed out."
  end
end
