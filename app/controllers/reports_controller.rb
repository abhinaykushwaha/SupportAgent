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
    @urgent_open_count = scope.where(status: "open", priority: %w[high critical]).count
    @bot_replied_count = Message.where(conversation_id: scope.select(:id), sender_type: "bot").distinct.count(:conversation_id)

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

    resolution_durations = resolved.pluck(:created_at, :resolved_at).map { |c, r| [ r - c, 0.0 ].max }.sort
    @p50_resolution_seconds = percentile(resolution_durations, 0.50).round(1)
    @p90_resolution_seconds = percentile(resolution_durations, 0.90).round(1)

    build_weekly_cycle_chart(scope)
  end

  private

  def percentile(sorted_values, pct)
    return 0.0 if sorted_values.empty?

    idx = (pct * (sorted_values.length - 1)).round
    sorted_values[idx]
  end

  def build_weekly_cycle_chart(scope)
    now = Time.current
    buckets = (0..3).map do |offset|
      week_start = (3 - offset).weeks.ago(now).beginning_of_week
      week_end = week_start.end_of_week
      {
        label: week_start.strftime("%b %d"),
        x_center: 70 + (offset * 95),
        range: week_start..week_end,
        points: []
      }
    end

    recent_convs = scope.includes(:app)
                        .where(created_at: buckets.first[:range].begin..buckets.last[:range].end)
                        .where("resolved_at IS NOT NULL OR first_response_at IS NOT NULL")
                        .limit(200)

    all_durations = []
    recent_convs.each do |conv|
      end_time = conv.resolved_at || conv.first_response_at
      secs = [ end_time - conv.created_at, 0.0 ].max
      bucket = buckets.find { |b| b[:range].cover?(conv.created_at) }
      next unless bucket

      all_durations << secs
      bucket[:points] << { conv: conv, seconds: secs }
    end

    max_secs = [ all_durations.max.to_f, 60.0 ].max

    @cycle_dots = []
    p50_segments = []
    p90_segments = []

    buckets.each_with_index do |bucket, idx|
      durations = bucket[:points].map { |p| p[:seconds] }.sort
      p50 = percentile(durations, 0.50)
      p90 = percentile(durations, 0.90)

      x_left = idx.zero? ? 20 : bucket[:x_center] - 42
      x_right = idx == 3 ? 400 : bucket[:x_center] + 42

      y50 = scale_y(p50, max_secs)
      y90 = scale_y(p90, max_secs)
      p50_segments << [ x_left, y50, x_right ]
      p90_segments << [ x_left, y90, x_right ]

      bucket[:points].each do |pt|
        jitter = (pt[:conv].id % 19) - 9
        @cycle_dots << {
          cx: bucket[:x_center] + jitter,
          cy: scale_y(pt[:seconds], max_secs),
          label: "#{pt[:conv].chat_number}: #{pt[:seconds].round(1)}s"
        }
      end
    end

    @cycle_buckets = buckets
    @p50_path = stepped_svg_path(p50_segments)
    @p90_path = stepped_svg_path(p90_segments)
  end

  def scale_y(seconds, max_secs)
    ratio = [ seconds / max_secs, 1.0 ].min
    (150 - (ratio * 114)).round(1)
  end

  def stepped_svg_path(segments)
    return "" if segments.empty?

    parts = [ "M#{segments.first[0]} #{segments.first[1]}" ]
    segments.each_with_index do |(x_left, y, x_right), idx|
      parts << "L#{x_left} #{y}" if idx.positive?
      parts << "L#{x_right} #{y}"
    end
    parts.join(" ")
  end
end
