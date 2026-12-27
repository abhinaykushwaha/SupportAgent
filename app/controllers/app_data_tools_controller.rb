require "json"

class AppDataToolsController < ApplicationController
  before_action :load_and_authorize_app!
  before_action :ensure_self_service_enabled!

  def create
    fields = params[:allowed_fields].to_s.split(",").map(&:strip).reject(&:blank?).uniq
    input_schema = parse_json_object(params[:input_schema])

    tool = @app.data_tools.build(
      name: params[:name].to_s.strip,
      description: params[:description].to_s.strip,
      access_level: params[:access_level].presence || "user_verified",
      protocol: params[:protocol].presence || "rest_v1",
      endpoint_path: params[:endpoint_path].to_s.strip.presence,
      input_schema: input_schema,
      allowed_fields: fields,
      active: true
    )

    if tool.save
      AuditLog.create!(
        app: @app,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "app.data_tool_created",
        target_type: "DataTool",
        target_id: tool.id,
        metadata: { tool: tool.name, access_level: tool.access_level, protocol: tool.protocol },
        ip_address: request.remote_ip,
        created_at: Time.current
      )
      redirect_to app_settings_path(app_id: @app.id), notice: "Data tool '#{tool.name}' registered (#{tool.access_level}, #{tool.protocol})."
    else
      redirect_to app_settings_path(app_id: @app.id), alert: tool.errors.full_messages.to_sentence
    end
  rescue JSON::ParserError => e
    redirect_to app_settings_path(app_id: @app.id), alert: "Invalid input_schema JSON: #{e.message}"
  end

  def update
    tool = @app.data_tools.find(params[:id])

    updates = {}
    if params.key?(:active)
      updates[:active] = ActiveModel::Type::Boolean.new.cast(params[:active])
    end
    if params[:access_level].present? && DataTool::ACCESS_LEVELS.include?(params[:access_level])
      updates[:access_level] = params[:access_level]
    end
    if params[:protocol].present? && DataTool::PROTOCOLS.include?(params[:protocol])
      updates[:protocol] = params[:protocol]
    end
    if params.key?(:allowed_fields)
      updates[:allowed_fields] = params[:allowed_fields].to_s.split(",").map(&:strip).reject(&:blank?).uniq
    end

    if tool.update(updates)
      AuditLog.create!(
        app: @app,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "app.data_tool_updated",
        target_type: "DataTool",
        target_id: tool.id,
        metadata: { tool: tool.name, active: tool.active.to_s, access_level: tool.access_level },
        ip_address: request.remote_ip,
        created_at: Time.current
      )
      status_label = tool.active? ? "active" : "paused"
      redirect_to app_settings_path(app_id: @app.id), notice: "Tool '#{tool.name}' updated (#{status_label}, #{tool.access_level})."
    else
      redirect_to app_settings_path(app_id: @app.id), alert: tool.errors.full_messages.to_sentence
    end
  end

  def discover
    protocol = params[:protocol].presence || "rest_v1"

    result = DataTools::DiscoveryService.new.call(app: @app, protocol: protocol)
    AuditLog.create!(
      app: @app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "app.data_tools_discovered",
      target_type: "App",
      target_id: @app.id,
      metadata: { protocol: protocol, found: result[:found].to_s, created: result[:created].to_s },
      ip_address: request.remote_ip,
      created_at: Time.current
    )
    redirect_to app_settings_path(app_id: @app.id), notice: "Discovery complete (#{protocol}): #{result[:found]} found, #{result[:created]} new (pending approval), #{result[:updated]} updated."
  rescue DataTools::DiscoveryService::DiscoveryError => e
    redirect_to app_settings_path(app_id: @app.id), alert: "Tool discovery failed: #{e.message}"
  end

  def test
    tool = @app.data_tools.find(params[:id])
    sample_params = parse_json_object(params[:params_json])

    result = DataTools::ClientService.new.test_call(
      app: @app,
      tool: tool,
      admin: Current.agent,
      actor_type: "Agent",
      params: sample_params,
      test_user_id: params[:test_user_id].presence || "app_test_probe"
    )

    if result[:ok]
      flash[:notice] = "Test OK (#{result[:latency_ms]} ms) for '#{tool.name}': #{JSON.generate(result[:data])}"
    else
      flash[:alert] = "Test failed for '#{tool.name}': #{result[:error]}"
    end

    redirect_to app_settings_path(app_id: @app.id)
  rescue JSON::ParserError => e
    redirect_to app_settings_path(app_id: @app.id), alert: "Invalid test params JSON: #{e.message}"
  end

  def rotate_signing_key
    ec = OpenSSL::PKey::EC.generate("prime256v1")
    @app.update!(
      data_api_private_key_pem: ec.to_pem,
      data_api_public_key_pem: ec.public_to_pem
    )

    AuditLog.create!(
      app: @app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "app.data_api_key_rotated",
      target_type: "App",
      target_id: @app.id,
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    redirect_to app_settings_path(app_id: @app.id), notice: "ES256 Data API signing keypair rotated."
  end

  def destroy
    tool = @app.data_tools.find(params[:id])
    tool_name = tool.name
    tool.destroy!

    AuditLog.create!(
      app: @app,
      actor_type: "Agent",
      actor_id: Current.agent.id,
      action: "app.data_tool_removed",
      target_type: "App",
      target_id: @app.id,
      metadata: { tool: tool_name },
      ip_address: request.remote_ip,
      created_at: Time.current
    )

    redirect_to app_settings_path(app_id: @app.id), notice: "Data tool removed."
  end

  private

  def load_and_authorize_app!
    @app = policy_scope(App).find_param!(params[:app_id])
    authorize @app, :update?
  end

  def ensure_self_service_enabled!
    return if @app.self_service_data_tools_enabled?

    redirect_to app_settings_path(app_id: @app.id),
                alert: "Self-service Data Tools configuration is disabled by the platform admin for this app."
  end

  def parse_json_object(raw)
    return {} if raw.to_s.strip.blank?

    parsed = JSON.parse(raw.to_s)
    raise JSON::ParserError, "must be a JSON object" unless parsed.is_a?(Hash)

    parsed
  end
end
