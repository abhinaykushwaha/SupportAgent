class NotificationsController < ApplicationController
  def index
    @filter = params[:filter].presence || "all"
    base_scope = Current.agent.agent_notifications
    counts_row = base_scope.pick(
      Arel.sql("COUNT(*) FILTER (WHERE read_at IS NULL)"),
      Arel.sql("COUNT(*) FILTER (WHERE read_at IS NOT NULL)")
    )
    @unread_count = counts_row[0].to_i
    @read_count = counts_row[1].to_i

    scope = base_scope.includes(:app, :conversation).order(created_at: :desc)
    scope = case @filter
            when "unread" then scope.unread
            when "read" then scope.read
            else scope
            end
    @notifications, @pagination = paginate(scope, per_page: 25)
  end

  def open
    notification = Current.agent.agent_notifications.includes(:conversation).find_param!(params[:id])
    authorize notification.conversation, :show?
    notification.mark_read! unless prefetch_request?
    redirect_to conversation_path(notification.conversation)
  end

  def toggle_read
    notification = Current.agent.agent_notifications.find_param!(params[:id])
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

  private

  def prefetch_request?
    request.headers["Sec-Purpose"].to_s.include?("prefetch") ||
      request.headers["X-Purpose"] == "prefetch" ||
      request.headers["X-Sec-Purpose"].to_s.include?("prefetch")
  end
end
