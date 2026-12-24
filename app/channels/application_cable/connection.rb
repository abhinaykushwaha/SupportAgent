module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_agent, :current_contact, :current_app

    def connect
      authenticate_agent || authenticate_widget_contact || reject_unauthorized_connection
    end

    private

    def authenticate_agent
      raw_token = cookies.signed[:agent_session_token]
      session = AgentSession.find_active_by_token(raw_token)
      return false if session.nil? || !session.agent.active?
      return false if session.agent.otp_required_for_login? && !session.otp_verified?

      self.current_agent = session.agent
      true
    end

    def authenticate_widget_contact
      raw_token = request.params[:token].presence ||
                  request.headers["Authorization"]&.delete_prefix("Bearer ")&.strip
      session = WidgetSession.find_active_by_token(raw_token)
      return false if session.nil? || !session.app.active?

      self.current_app = session.app
      self.current_contact = session.contact
      true
    end
  end
end
