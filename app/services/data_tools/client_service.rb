require "net/http"
require "json"
require "securerandom"

module DataTools
  class ClientService
    TOKEN_TTL = 60
    TIMEOUT_SECONDS = 5
    MAX_PER_USER_PER_MINUTE = 10

    class UnverifiedUserError < StandardError; end
    class RateLimitExceededError < StandardError; end
    class ToolCallError < StandardError; end

    def initialize(http_client: nil, cache: Rails.cache)
      @http_client = http_client
      @cache = cache
    end

    def call(app:, contact:, tool_name:, params: {})
      validate_verified_contact!(app, contact)
      raise ToolCallError, "Data tools are not enabled on this app's plan" unless app.data_tools_allowed?
      tool = app.data_tools.active.find_by(name: tool_name.to_s)
      raise ToolCallError, "Unregistered or inactive tool: #{tool_name}" if tool.nil?
      raise ToolCallError, "App data API not configured" if app.data_api_base_url.blank? || app.data_api_private_key_pem.blank?

      enforce_rate_limit!(app, contact)

      token = sign_request_jwt(app: app, contact: contact, tool_name: tool.name)
      response_body = post_tool_request(app: app, tool: tool, token: token, params: params)

      filtered_data = extract_and_filter!(response_body, tool.allowed_fields)
      log_audit(app: app, contact: contact, tool: tool, ok: true)

      { ok: true, data: filtered_data }
    rescue UnverifiedUserError, RateLimitExceededError
      raise
    rescue StandardError => e
      log_audit(app: app, contact: contact, tool: tool, ok: false) if tool
      raise ToolCallError, e.message
    end

    private

    def validate_verified_contact!(app, contact)
      if contact.nil? || !contact.verified? || contact.external_user_id.blank? || contact.app_id != app.id
        raise UnverifiedUserError, "Data reads require a verified session for this app"
      end
    end

    def enforce_rate_limit!(app, contact)
      key = "data_tools:rl:#{app.id}:#{contact.id}:#{Time.current.to_i / 60}"
      count = @cache.increment(key, 1, expires_in: 2.minutes) || 1
      raise RateLimitExceededError, "Too many data tool requests" if count > MAX_PER_USER_PER_MINUTE
    end

    def sign_request_jwt(app:, contact:, tool_name:)
      now = Time.current.to_i
      private_key = OpenSSL::PKey::EC.new(app.data_api_private_key_pem)
      claims = {
        iss: "support-system",
        aud: app.slug,
        sub: contact.external_user_id,
        scope: tool_name,
        jti: SecureRandom.uuid,
        iat: now,
        exp: now + TOKEN_TTL
      }
      JWT.encode(claims, private_key, "ES256")
    end

    def post_tool_request(app:, tool:, token:, params:)
      uri = URI.parse("#{app.data_api_base_url.chomp('/')}/tools/#{tool.name}")
      unless uri.scheme == "https" || (Rails.env.local? && %w[localhost 127.0.0.1].include?(uri.host))
        raise ToolCallError, "Data API URL must use HTTPS"
      end

      if @http_client
        return @http_client.call(uri: uri, token: token, body: { params: params })
      end

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = TIMEOUT_SECONDS
      http.read_timeout = TIMEOUT_SECONDS

      req = Net::HTTP::Post.new(uri.request_uri)
      req["Content-Type"] = "application/json"
      req["Authorization"] = "Bearer #{token}"
      req.body = JSON.generate({ params: params })

      res = http.request(req)
      raise ToolCallError, "App API HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)

      JSON.parse(res.body)
    end

    def extract_and_filter!(parsed, allowed_fields)
      raise ToolCallError, "App API returned ok=false" unless parsed.is_a?(Hash) && parsed["ok"] == true

      raw_data = parsed["data"]
      raise ToolCallError, "Invalid data payload" unless raw_data.is_a?(Hash)

      raw_data.slice(*allowed_fields)
    end

    def log_audit(app:, contact:, tool:, ok:)
      AuditLog.create!(
        app_id: app.id,
        actor_type: "Contact",
        actor_id: contact.id,
        action: "data_tool.called",
        target_type: "DataTool",
        target_id: tool.id,
        metadata: { tool: tool.name, ok: ok.to_s },
        created_at: Time.current
      )
    end
  end
end
