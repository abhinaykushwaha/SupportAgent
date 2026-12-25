module Admin
  class DashboardController < Admin::BaseController
    def index
      @pending_apps = App.pending_approval.includes(:plan).order(created_at: :desc)
      @apps = App.includes(:plan).order(:name)
      @agents = Agent.includes(:apps).order(:name)
      @recent_audit_logs = AuditLog.includes(:app).order(created_at: :desc).limit(15)
      @stats = {
        apps_count: App.count,
        pending_count: App.pending_approval.count,
        agents_count: Agent.count,
        conversations_count: Conversation.count
      }
    end
  end
end
