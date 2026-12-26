class ReportsController < ApplicationController
  def index
    authorize Conversation, :index?
    @apps = policy_scope(App).order(:name)
    scope = policy_scope(Conversation)
    scope = scope.where(app_id: params[:app_id]) if params[:app_id].present?

    @total_count = scope.count
    @open_count = scope.where(status: "open").count
    @bot_count = scope.where(status: "bot").count
    @resolved_count = scope.where(status: "resolved").count
    @handoff_count = scope.where.not(handoff_reason: nil).count

    @ai_deflection_rate = if @total_count.positive?
      ai_resolved = scope.where(status: "resolved", handoff_reason: nil).count
      ((ai_resolved.to_f / @total_count) * 100).round(1)
    else
      0.0
    end

    responded = scope.where.not(first_response_at: nil)
    @avg_first_response_seconds = if responded.exists?
      responded.average(Arel.sql("EXTRACT(EPOCH FROM (first_response_at - created_at))")).to_f.round(1)
    else
      0.0
    end

    resolved = scope.where.not(resolved_at: nil)
    @avg_resolution_seconds = if resolved.exists?
      resolved.average(Arel.sql("EXTRACT(EPOCH FROM (resolved_at - created_at))")).to_f.round(1)
    else
      0.0
    end
  end
end
