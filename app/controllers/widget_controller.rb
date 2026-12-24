class WidgetController < ApplicationController
  skip_before_action :require_authenticated_agent
  after_action :apply_frame_ancestors_csp, only: :show

  def show
    @app = App.find_by(slug: params[:app].to_s, active: true)
    if @app.nil?
      render plain: "Support widget not found", status: :not_found
      return
    end

    @webview = ActiveModel::Type::Boolean.new.cast(params[:webview])
    render layout: "widget"
  end

  def sample
    if Rails.env.production?
      head :not_found
      return
    end

    @app = App.find_by(slug: params[:app].presence || "example-social", active: true)
    render layout: false
  end

  private

  def apply_frame_ancestors_csp
    return if @app.nil? || request.content_security_policy.nil?

    allowed = Array(@app.allowed_domains).filter_map do |origin|
      uri = URI.parse(origin.to_s)
      next unless %w[http https].include?(uri.scheme) && uri.host.present?

      port_part = uri.port && ![ 80, 443 ].include?(uri.port) ? ":#{uri.port}" : ""
      "#{uri.scheme}://#{uri.host}#{port_part}"
    rescue URI::InvalidURIError
      nil
    end

    policy = request.content_security_policy.dup
    policy.frame_ancestors(*([ :self ] + allowed).uniq)
    policy.style_src(:self, :https, :unsafe_inline)
    request.content_security_policy = policy
  end
end
