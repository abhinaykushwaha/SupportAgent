module Admin
  class BaseController < ActionController::Base
    include Paginatable

    allow_browser versions: :modern

    before_action :resume_platform_admin_session
    before_action :require_authenticated_platform_admin
    helper_method :current_platform_admin, :current_agent

    layout "application"

    private

    def current_platform_admin
      Current.platform_admin
    end

    def current_agent
      nil
    end

    def resume_platform_admin_session
      raw_token = cookies.signed[:platform_admin_session_token]
      session = PlatformAdminSession.find_active_by_token(raw_token)
      return if session.nil? || !session.platform_admin.active?

      Current.platform_admin_session = session
      Current.platform_admin = session.platform_admin
    end

    def require_authenticated_platform_admin
      if Current.platform_admin.nil?
        redirect_to root_path, alert: "Unauthorized."
        return
      end

      if Current.platform_admin.otp_required_for_login? && !Current.platform_admin_session.otp_verified?
        redirect_to admin_two_factor_path, alert: "Please verify your Platform Admin 2FA code."
      end
    end

    def start_platform_admin_session(platform_admin, otp_verified: false)
      session, raw_token = PlatformAdminSession.issue_for(
        platform_admin: platform_admin,
        ip_address: request.remote_ip,
        user_agent: request.user_agent,
        otp_verified: otp_verified
      )
      cookies.signed[:platform_admin_session_token] = {
        value: raw_token,
        httponly: true,
        same_site: :lax,
        secure: Rails.env.production?,
        expires: PlatformAdminSession::SESSION_TTL.from_now
      }
      Current.platform_admin_session = session
      Current.platform_admin = platform_admin
    end

    def terminate_platform_admin_session
      Current.platform_admin_session&.destroy
      cookies.delete(:platform_admin_session_token)
      Current.platform_admin_session = nil
      Current.platform_admin = nil
    end
  end
end
