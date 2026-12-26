class NotificationsController < ApplicationController
  def index
    @filter = params[:filter].presence || "all"
    scope = Current.agent.agent_notifications.includes(:app, :conversation).order(created_at: :desc)
    scope = case @filter
            when "unread" then scope.unread
            when "read" then scope.read
            else scope
            end
    @notifications = scope.limit(100)
    @unread_count = Current.agent.agent_notifications.unread.count
    @read_count = Current.agent.agent_notifications.read.count
  end

  def toggle_read
    notification = Current.agent.agent_notifications.find(params[:id])
    if notification.read?
      notification.mark_unread!
    else
      notification.mark_read!
    end
    redirect_back fallback_location: notifications_path
  end

  def mark_all_read
    Current.agent.agent_notifications.unread.update_all(read_at: Time.current)
    redirect_back fallback_location: notifications_path, notice: "All notifications marked as read."
  end

  def mark_all_unread
    Current.agent.agent_notifications.read.update_all(read_at: nil)
    redirect_back fallback_location: notifications_path, notice: "All notifications marked as unread."
  end
end
