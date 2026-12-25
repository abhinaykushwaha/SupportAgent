module Admin
  class SessionsController < Admin::BaseController
    skip_before_action :require_authenticated_platform_admin, only: %i[new create]
    rate_limit to: 5, within: 5.minutes, only: :create, with: -> { redirect_to admin_login_path, alert: "Too many admin login attempts. Try again later." }

    def new
    end

    def create
      admin = PlatformAdmin.authenticate_by(
        email: params[:email].to_s.strip.downcase,
        password: params[:password]
      )

      if admin&.active?
        start_platform_admin_session(admin, otp_verified: false)
        AuditLog.create!(
          actor_type: "PlatformAdmin",
          actor_id: admin.id,
          action: "platform_admin.login",
          ip_address: request.remote_ip,
          created_at: Time.current
        )
        redirect_to admin_two_factor_path
      else
        flash.now[:alert] = "Invalid platform admin credentials."
        render :new, status: :unprocessable_entity
      end
    end

    def destroy
      if Current.platform_admin
        AuditLog.create!(
          actor_type: "PlatformAdmin",
          actor_id: Current.platform_admin.id,
          action: "platform_admin.logout",
          ip_address: request.remote_ip,
          created_at: Time.current
        )
      end
      terminate_platform_admin_session
      redirect_to admin_login_path, notice: "Platform Admin signed out."
    end
  end
end
