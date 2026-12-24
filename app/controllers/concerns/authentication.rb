module Authentication
  extend ActiveSupport::Concern

  included do
    before_action :resume_agent_session
    before_action :require_authenticated_agent
    helper_method :current_agent
  end

  private

  def current_agent
    Current.agent
  end

  def pundit_user
    current_agent
  end

  def resume_agent_session
    raw_token = cookies.signed[:agent_session_token]
    session = AgentSession.find_active_by_token(raw_token)
    return if session.nil? || !session.agent.active?

    Current.agent_session = session
    Current.agent = session.agent
  end

  def require_authenticated_agent
    if Current.agent.nil?
      redirect_to new_session_path, alert: "Please sign in to continue."
      return
    end

    if Current.agent.otp_required_for_login? && !Current.agent_session.otp_verified?
      redirect_to new_two_factor_path, alert: "Please verify your 2FA code."
    end
  end

  def start_agent_session(agent, otp_verified: false)
    session, raw_token = AgentSession.issue_for(
      agent: agent,
      ip_address: request.remote_ip,
      user_agent: request.user_agent,
      otp_verified: otp_verified
    )
    cookies.signed[:agent_session_token] = {
      value: raw_token,
      httponly: true,
      same_site: :lax,
      secure: Rails.env.production?,
      expires: AgentSession::SESSION_TTL.from_now
    }
    Current.agent_session = session
    Current.agent = agent
  end

  def terminate_agent_session
    Current.agent_session&.destroy
    cookies.delete(:agent_session_token)
    Current.agent_session = nil
    Current.agent = nil
  end
end
