class ApplicationController < ActionController::Base
  include Authentication
  include Pundit::Authorization
  include Paginatable

  allow_browser versions: :modern

  rescue_from Pundit::NotAuthorizedError, with: :handle_unauthorized

  private

  def pundit_user
    current_agent
  end

  def handle_unauthorized
    respond_to do |format|
      format.html { redirect_to root_path, alert: "You are not authorized to perform this action." }
      format.json { render json: { error: "Forbidden" }, status: :forbidden }
    end
  end

  def campaign_preview_allowed?
    return true if Rails.env.local?
    return true if current_agent&.admin?

    raw_token = cookies.signed[:platform_admin_session_token]
    return false if raw_token.blank?

    session = PlatformAdminSession.find_active_by_token(raw_token)
    session.present? && session.platform_admin&.active? &&
      (!session.platform_admin.otp_required_for_login? || session.otp_verified?)
  end

  def resolve_active_campaign(app: nil)
    result = Campaigns::ResolverService.new.call(
      request: request,
      app: app,
      preview_allowed: campaign_preview_allowed?
    )
    @active_campaign = result[:campaign]
    @visitor_country = result[:country]
    @campaign_preview = result[:preview]
  end
end
