require "net/http"
require "json"
require "securerandom"

module DataTools
  class ClientService
    TOKEN_TTL = 60
    TIMEOUT_SECONDS = 5
    MAX_PER_USER_PER_MINUTE = 10
    MAX_PUBLIC_PER_APP_PER_MINUTE = 60

    class UnverifiedUserError < StandardError; end
    class RateLimitExceededError < StandardError; end
    class ToolCallError < StandardError; end

    def initialize(http_client: nil, cache: Rails.cache)
      @http_client = http_client
      @cache = cache
    end

    def call(app:, contact:, tool_name:, params: {})
      raise ToolCallError, "Data tools are not enabled on this app's plan" unless app.data_tools_allowed?

      tool = app.data_tools.active.find_by(name: tool_name.to_s)
      raise ToolCallError, "Unregistered or inactive tool: #{tool_name}" if tool.nil?

      subject = authorize_and_resolve_subject!(app: app, contact: contact, tool: tool)
      raise ToolCallError, "App data API not configured" if app.data_api_base_url.blank? || app.data_api_private_key_pem.blank?

      enforce_rate_limit!(app: app, contact: contact, tool: tool)
      sanitized_params = tool.sanitize_and_validate_arguments!(params)

      token = sign_request_jwt(app: app, subject: subject, tool_name: tool.name)
      response_body = dispatch_tool_request(app: app, tool: tool, token: token, params: sanitized_params)

      filtered_data = extract_and_filter!(response_body, tool)
      log_audit(app: app, actor_type: contact ? "Contact" : "Guest", actor_id: contact&.id, tool: tool, action: "data_tool.called", ok: true)

      { ok: true, data: filtered_data }
    rescue UnverifiedUserError, RateLimitExceededError
      raise
    rescue StandardError => e
      log_audit(app: app, actor_type: contact ? "Contact" : "Guest", actor_id: contact&.id, tool: tool, action: "data_tool.called", ok: false) if tool
      raise ToolCallError, e.message
    end

    # Used by authenticated PlatformAdmin or enabled App Admin from their test console.
    def test_call(app:, tool:, admin:, params: {}, test_user_id: "admin_test_probe", actor_type: "PlatformAdmin")
      raise ToolCallError, "App data API not configured" if app.data_api_base_url.blank? || app.data_api_private_key_pem.blank?

      sanitized_params = tool.sanitize_and_validate_arguments!(params)
      subject = tool.public_catalog? ? "public_catalog" : test_user_id.to_s.strip.presence || "admin_test_probe"
      token = sign_request_jwt(app: app, subject: subject, tool_name: tool.name)

      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      response_body = dispatch_tool_request(app: app, tool: tool, token: token, params: sanitized_params)
      filtered_data = extract_and_filter!(response_body, tool)
      latency_ms = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round

      log_audit(app: app, actor_type: actor_type, actor_id: admin&.id, tool: tool, action: "data_tool.tested", ok: true)

      { ok: true, data: filtered_data, latency_ms: latency_ms, protocol: tool.protocol, access_level: tool.access_level }
    rescue StandardError => e
      log_audit(app: app, actor_type: actor_type, actor_id: admin&.id, tool: tool, action: "data_tool.tested", ok: false) if tool
      { ok: false, error: e.message }
    end

    private

    def authorize_and_resolve_subject!(app:, contact:, tool:)
      if contact.present? && contact.app_id != app.id
        raise UnverifiedUserError, "Data reads require a session belonging to this app"
      end

      if tool.public_catalog?
        return "public_catalog"
      end

      if contact.nil? || !contact.verified? || contact.external_user_id.blank?
        raise UnverifiedUserError, "Data reads require a verified session for this app"
      end

      contact.external_user_id
    end

    def enforce_rate_limit!(app:, contact:, tool:)
      bucket = Time.current.to_i / 60
      if contact.present?
        key = "data_tools:rl:#{app.id}:#{contact.id}:#{bucket}"
        count = @cache.increment(key, 1, expires_in: 2.minutes) || 1
        raise RateLimitExceededError, "Too many data tool requests" if count > MAX_PER_USER_PER_MINUTE
      elsif tool.public_catalog?
        key = "data_tools:rl_pub:#{app.id}:#{bucket}"
        count = @cache.increment(key, 1, expires_in: 2.minutes) || 1
        raise RateLimitExceededError, "Too many public catalog tool requests" if count > MAX_PUBLIC_PER_APP_PER_MINUTE
      end
    end

    def sign_request_jwt(app:, subject:, tool_name:)
      now = Time.current.to_i
      private_key = OpenSSL::PKey::EC.new(app.data_api_private_key_pem)
      claims = {
        iss: "support-system",
        aud: app.slug,
        sub: subject,
        scope: tool_name,
        jti: SecureRandom.uuid,
        iat: now,
        exp: now + TOKEN_TTL
      }
      JWT.encode(claims, private_key, "ES256")
    end

    def dispatch_tool_request(app:, tool:, token:, params:)
      if tool.mcp_http?
        uri = parse_and_validate_uri!(app.data_api_base_url.chomp("/"))
        payload = {
          jsonrpc: "2.0",
          id: SecureRandom.uuid,
          method: "tools/call",
          params: {
            name: tool.name,
            arguments: params
          }
        }
      else
        uri = parse_and_validate_uri!("#{app.data_api_base_url.chomp('/')}#{tool.resolved_endpoint_path}")
        payload = { params: params }
      end

      if @http_client
        return @http_client.call(uri: uri, token: token, body: payload)
      end

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = TIMEOUT_SECONDS
      http.read_timeout = TIMEOUT_SECONDS

      req = Net::HTTP::Post.new(uri.request_uri)
      req["Content-Type"] = "application/json"
      req["Accept"] = "application/json"
      req["Authorization"] = "Bearer #{token}"
      req.body = JSON.generate(payload)

      res = http.request(req)
      raise ToolCallError, "App API HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)

      JSON.parse(res.body)
    end

    def parse_and_validate_uri!(raw_url)
      uri = URI.parse(raw_url)
      unless uri.scheme == "https" || (Rails.env.local? && %w[localhost 127.0.0.1].include?(uri.host))
        raise ToolCallError, "Data API URL must use HTTPS"
      end

      uri
    end

    def extract_and_filter!(parsed, tool)
      raw_data = if tool.mcp_http?
        extract_mcp_payload!(parsed)
      else
        raise ToolCallError, "App API returned ok=false" unless parsed.is_a?(Hash) && parsed["ok"] == true

        parsed["data"]
      end

      raise ToolCallError, "Invalid data payload" unless raw_data.is_a?(Hash)

      if tool.allowed_fields.any?
        raw_data.slice(*tool.allowed_fields)
      else
        {}
      end
    end

    def extract_mcp_payload!(parsed)
      raise ToolCallError, "Invalid MCP response" unless parsed.is_a?(Hash)
      if parsed["error"].is_a?(Hash)
        raise ToolCallError, "MCP error: #{parsed['error']['message'].to_s.truncate(120)}"
      end

      result = parsed["result"]
      raise ToolCallError, "Missing MCP result" unless result.is_a?(Hash)
      raise ToolCallError, "MCP tool returned error" if result["isError"] == true

      return result["structuredContent"] if result["structuredContent"].is_a?(Hash)

      text_item = Array(result["content"]).find { |item| item.is_a?(Hash) && item["type"] == "text" && item["text"].is_a?(String) }
      raise ToolCallError, "MCP result missing structured or JSON text content" unless text_item

      JSON.parse(text_item["text"])
    rescue JSON::ParserError
      raise ToolCallError, "MCP text content was not valid JSON"
    end

    def log_audit(app:, actor_type:, actor_id:, tool:, action:, ok:)
      AuditLog.create!(
        app_id: app.id,
        actor_type: actor_type,
        actor_id: actor_id,
        action: action,
        target_type: "DataTool",
        target_id: tool.id,
        metadata: { tool: tool.name, access_level: tool.access_level, protocol: tool.protocol, ok: ok.to_s },
        created_at: Time.current
      )
    end
  end
end
