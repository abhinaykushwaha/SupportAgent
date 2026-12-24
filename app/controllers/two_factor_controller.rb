class TwoFactorController < ApplicationController
  skip_before_action :require_authenticated_agent
  before_action :require_pending_agent_session
  rate_limit to: 10, within: 3.minutes, only: :create, with: -> { redirect_to new_two_factor_path, alert: "Too many 2FA attempts. Try again later." }

  def new
    @agent = Current.agent
    unless @agent.otp_required_for_login?
      @agent.ensure_otp_secret!
      @provisioning_uri = @agent.otp_provisioning_uri
      @qr_code = RQRCode::QRCode.new(@provisioning_uri)
    end
  end

  def create
    @agent = Current.agent

    if @agent.verify_otp(params[:code])
      @agent.update!(otp_required_for_login: true, last_login_at: Time.current)
      Current.agent_session.update!(otp_verified: true)

      AuditLog.create!(
        actor_type: "Agent",
        actor_id: @agent.id,
        action: "agent.2fa_verified",
        ip_address: request.remote_ip,
        created_at: Time.current
      )

      redirect_to conversations_path, notice: "Signed in."
    else
      unless @agent.otp_required_for_login?
        @provisioning_uri = @agent.otp_provisioning_uri
        @qr_code = RQRCode::QRCode.new(@provisioning_uri)
      end
      flash.now[:alert] = "Invalid verification code."
      render :new, status: :unprocessable_entity
    end
  end

  private

  def require_pending_agent_session
    return if Current.agent.present? && Current.agent_session.present?

    redirect_to new_session_path, alert: "Please sign in first."
  end
end
