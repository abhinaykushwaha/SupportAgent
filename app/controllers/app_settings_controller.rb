class AppSettingsController < ApplicationController
  def index
    @apps = policy_scope(App).includes(:plan).order(:name)
    @app = params[:app_id].present? ? @apps.find_by(id: params[:app_id]) : @apps.first
    load_index_context
  end

  def generate_widget_signing_key
    @apps = policy_scope(App).includes(:plan).order(:name)
    @app = @apps.find_param!(params[:id])
    authorize @app, :update?

    ec = OpenSSL::PKey::EC.generate("prime256v1")
    @app.update!(signing_public_key: ec.public_to_pem)

    AuditLog.create!(
      app: @app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "app.widget_key_generated",
      target_type: "App",
      target_id: @app.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    load_index_context
    @generated_widget_private_key = ec.to_pem
    response.headers["Cache-Control"] = "no-store"
    flash.now[:notice] = "Widget ES256 keypair generated. Copy the private key now â€” it is shown only once."
    render :index
  end

  def update
    @app = policy_scope(App).find_param!(params[:id])
    authorize @app, :update?

    domains = params[:allowed_domains_text].to_s.split(/[\n,]+/).map(&:strip).reject(&:blank?).uniq
    branding = (@app.branding || {}).merge(
      "welcome_text" => params[:welcome_text].to_s.strip.presence || @app.branding&.dig("welcome_text"),
      "primary_color" => params.key?(:primary_color) ? (params[:primary_color].to_s.strip.presence || App::DEFAULT_WIDGET_COLOR) : (@app.branding&.dig("primary_color") || App::DEFAULT_WIDGET_COLOR),
      "font_family" => params.key?(:font_family) ? (params[:font_family].to_s.strip.presence || "system") : (@app.branding&.dig("font_family") || "system")
    ).compact

    flags = (@app.feature_flags || {}).dup
    if params[:feature_flags].is_a?(ActionController::Parameters) || params[:feature_flags].is_a?(Hash)
      App::FEATURES.each do |feat|
        next unless params[:feature_flags].key?(feat)

        flags[feat] = ActiveModel::Type::Boolean.new.cast(params[:feature_flags][feat])
      end
    end

    update_attrs = {
      name: params[:name].to_s.strip.presence || @app.name,
      allowed_domains: domains,
      branding: branding,
      signing_public_key: params[:signing_public_key].presence || @app.signing_public_key,
      ai_instructions: params[:ai_instructions],
      feature_flags: flags
    }
    if @app.self_service_data_tools_enabled? && params.key?(:data_api_base_url)
      update_attrs[:data_api_base_url] = params[:data_api_base_url].to_s.strip.presence
    end

    @app.update!(update_attrs)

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
  rescue ActiveRecord::RecordInvalid => e
    redirect_to app_settings_path(app_id: @app.id), alert: e.record.errors.full_messages.to_sentence
  end

  def update_agent
    @app = policy_scope(App).find_param!(params[:id])
    authorize @app, :update?

    agent = Agent.joins(:app_memberships)
                 .where(app_memberships: { app_id: @app.id })
                 .find(params[:agent_id])

    flags = (agent.feature_flags || {}).dup
    if params[:feature_flags].is_a?(ActionController::Parameters) || params[:feature_flags].is_a?(Hash)
      Agent::FEATURES.each do |feat|
        next unless params[:feature_flags].key?(feat)

        flags[feat] = ActiveModel::Type::Boolean.new.cast(params[:feature_flags][feat])
      end
    end

    attrs = { feature_flags: flags }
    if params.key?(:active) && agent.id != Current.agent.id
      attrs[:active] = ActiveModel::Type::Boolean.new.cast(params[:active])
    end

    agent.update!(attrs)

    AuditLog.create!(
      app: @app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "agent.features_updated",
      target_type: "Agent",
      target_id: agent.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    redirect_to app_settings_path(app_id: @app.id), notice: "Permissions updated for #{agent.name}."
  end

  private

  def load_index_context
    if @app
      authorize(@app, :show?)
      @team_agents = Agent.joins(:app_memberships)
                          .where(app_memberships: { app_id: @app.id })
                          .distinct
                          .order(:name)
      @data_tools = @app.self_service_data_tools_enabled? ? @app.data_tools.order(:name) : []
    else
      @team_agents = []
      @data_tools = []
    end
  end
end
