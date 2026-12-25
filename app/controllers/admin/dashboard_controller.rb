module Admin
  class DashboardController < ApplicationController
    def index
      authorize App, :create?

      @apps = App.order(:name)
      @agents = Agent.includes(:apps).order(:name)
      @recent_audit_logs = AuditLog.includes(:app).order(created_at: :desc).limit(15)
      @stats = {
        apps_count: App.count,
        agents_count: Agent.count,
        conversations_count: Conversation.count,
        audit_logs_count: AuditLog.count
      }
    end
  end
end
