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
end
