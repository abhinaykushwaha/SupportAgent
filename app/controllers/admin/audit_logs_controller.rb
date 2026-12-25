module Admin
  class AuditLogsController < ApplicationController
    def index
      authorize App, :create?

      @apps = App.order(:name)
      scope = AuditLog.includes(:app).order(created_at: :desc)
      scope = scope.where(app_id: params[:app_id]) if params[:app_id].present?
      scope = scope.where(action: params[:action_name]) if params[:action_name].present?
      @audit_logs = scope.limit(100)
    end
  end
end
