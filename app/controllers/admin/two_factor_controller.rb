module Admin
  class TwoFactorController < Admin::BaseController
    skip_before_action :require_authenticated_platform_admin
    before_action :require_pending_platform_admin_session
    rate_limit to: 5, within: 5.minutes, only: :create, with: -> { redirect_to admin_two_factor_path, alert: "Too many 2FA attempts. Try again later." }

    def new
      @platform_admin = Current.platform_admin
      unless @platform_admin.otp_required_for_login?
        @platform_admin.ensure_otp_secret!
        @provisioning_uri = @platform_admin.otp_provisioning_uri
        @qr_code = RQRCode::QRCode.new(@provisioning_uri)
      end
    end

    def create
      @platform_admin = Current.platform_admin

      if @platform_admin.verify_otp(params[:code])
        @platform_admin.update!(otp_required_for_login: true, last_login_at: Time.current)
        Current.platform_admin_session.update!(otp_verified: true)

        AuditLog.create!(
          actor_type: "PlatformAdmin",
          actor_id: @platform_admin.id,
          action: "platform_admin.2fa_verified",
          ip_address: request.remote_ip,
          created_at: Time.current
        )
        redirect_to admin_root_path, notice: "Platform Admin authenticated."
      else
        unless @platform_admin.otp_required_for_login?
          @provisioning_uri = @platform_admin.otp_provisioning_uri
          @qr_code = RQRCode::QRCode.new(@provisioning_uri)
        end
        flash.now[:alert] = "Invalid 2FA code."
        render :new, status: :unprocessable_entity
      end
    end

    private

    def require_pending_platform_admin_session
      return if Current.platform_admin.present? && Current.platform_admin_session.present?

      redirect_to admin_login_path, alert: "Please sign in as Platform Admin first."
    end
  end
end
