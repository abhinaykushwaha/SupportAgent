class AppSettingsController < ApplicationController
  def index
    @apps = policy_scope(App).includes(:plan).order(:name)
    @app = params[:app_id].present? ? @apps.find_by(id: params[:app_id]) : @apps.first
    authorize(@app, :show?) if @app
  end

  def update
    @app = policy_scope(App).find(params[:id])
    authorize @app, :update?

    domains = params[:allowed_domains_text].to_s.split(/[\n,]+/).map(&:strip).reject(&:blank?).uniq
    branding = (@app.branding || {}).merge(
      "welcome_text" => params[:welcome_text].to_s.strip.presence || @app.branding&.dig("welcome_text"),
      "primary_color" => params[:primary_color].to_s.strip.presence || @app.branding&.dig("primary_color") || "#0f172a"
    ).compact

    @app.update!(
      allowed_domains: domains,
      branding: branding,
      signing_public_key: params[:signing_public_key].presence || @app.signing_public_key,
      ai_instructions: params[:ai_instructions]
    )

    AuditLog.create!(
      app: @app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "app.settings_updated",
      target_type: "App",
      target_id: @app.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    redirect_to app_settings_path(app_id: @app.id), notice: "App settings updated."
  end
end
