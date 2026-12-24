module WidgetAuthentication
  extend ActiveSupport::Concern

  included do
    before_action :require_widget_session
  end

  private

  def require_widget_session
    token = request.headers["Authorization"]&.delete_prefix("Bearer ")&.strip
    session = WidgetSession.find_active_by_token(token)

    if session.nil? || !session.app.active?
      render json: { error: "Unauthorized" }, status: :unauthorized
      return
    end

    Current.widget_session = session
    Current.app = session.app
    Current.contact = session.contact
  end
end
