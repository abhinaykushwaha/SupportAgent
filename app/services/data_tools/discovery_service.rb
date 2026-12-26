require "net/http"
require "json"
require "securerandom"

module DataTools
  # Discovers read-only tools advertised by an app's MCP HTTP server (`tools/list`)
  # or REST v1 manifest (`GET /tools`). All newly discovered tools are saved as
  # `active: false` so a PlatformAdmin must review allowed_fields and approve them.
  class DiscoveryService
    TOKEN_TTL = 60
    TIMEOUT_SECONDS = 5

    class DiscoveryError < StandardError; end

    def initialize(http_client: nil)
      @http_client = http_client
    end

    def call(app:, protocol: "rest_v1")
      raise DiscoveryError, "App data API not configured" if app.data_api_base_url.blank? || app.data_api_private_key_pem.blank?
      raise DiscoveryError, "Unsupported protocol: #{protocol}" unless DataTool::PROTOCOLS.include?(protocol.to_s)

      protocol = protocol.to_s
      token = sign_discovery_jwt(app: app)
      raw_tools = fetch_tool_list(app: app, protocol: protocol, token: token)

      created = 0
      updated = 0

      raw_tools.each do |spec|
        next unless spec.is_a?(Hash)

        name = spec["name"].to_s.strip
        next unless name.match?(/\A[a-z0-9_]+\z/)

        allowed_fields = Array(spec["allowed_fields"] || spec["fields"]).map(&:to_s).map(&:strip).reject(&:blank?).uniq
        input_schema = spec["inputSchema"].is_a?(Hash) ? spec["inputSchema"] : (spec["input_schema"].is_a?(Hash) ? spec["input_schema"] : {})
        access_level = spec["access_level"].to_s
        access_level = "user_verified" unless DataTool::ACCESS_LEVELS.include?(access_level)
        endpoint_path = spec["endpoint_path"].to_s.strip.presence

        tool = app.data_tools.find_or_initialize_by(name: name)
        is_new = tool.new_record?

        tool.description = spec["description"].to_s.strip.presence || tool.description
        tool.protocol = protocol
        tool.input_schema = input_schema if input_schema.present? || is_new
        tool.endpoint_path = endpoint_path if protocol == "rest_v1" && endpoint_path.present?

        if is_new
          # Newly discovered tools NEVER auto-activate or auto-grant public_catalog access.
          tool.active = false
          tool.access_level = "user_verified"
          tool.allowed_fields = allowed_fields
          tool.save!
          created += 1
        else
          # Never silently widen allowed_fields or change access_level on existing approved tools.
          tool.allowed_fields = allowed_fields if tool.allowed_fields.empty? && allowed_fields.any?
          tool.save!
          updated += 1
        end
      end

      { ok: true, found: raw_tools.size, created: created, updated: updated }
    rescue DiscoveryError
      raise
    rescue StandardError => e
      raise DiscoveryError, e.message
    end

    private

    def sign_discovery_jwt(app:)
      now = Time.current.to_i
      private_key = OpenSSL::PKey::EC.new(app.data_api_private_key_pem)
      claims = {
        iss: "support-system",
        aud: app.slug,
        sub: "tools_discovery",
        scope: "tools/list",
        jti: SecureRandom.uuid,
        iat: now,
        exp: now + TOKEN_TTL
      }
      JWT.encode(claims, private_key, "ES256")
    end

    def fetch_tool_list(app:, protocol:, token:)
      if protocol == "mcp_http"
        uri = parse_and_validate_uri!(app.data_api_base_url.chomp("/"))
        payload = { jsonrpc: "2.0", id: SecureRandom.uuid, method: "tools/list", params: {} }
        parsed = perform_request(uri: uri, method: :post, token: token, body: payload)
        list = parsed.dig("result", "tools")
        raise DiscoveryError, "Invalid MCP tools/list response" unless list.is_a?(Array)

        list
      else
        uri = parse_and_validate_uri!("#{app.data_api_base_url.chomp('/')}/tools")
        parsed = perform_request(uri: uri, method: :get, token: token)
        list = parsed.is_a?(Hash) ? (parsed["tools"] || parsed["data"]) : nil
        raise DiscoveryError, "Invalid REST tools manifest response" unless list.is_a?(Array)

        list
      end
    end

    def perform_request(uri:, method:, token:, body: nil)
      if @http_client
        return @http_client.call(uri: uri, method: method, token: token, body: body)
      end

      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = (uri.scheme == "https")
      http.open_timeout = TIMEOUT_SECONDS
      http.read_timeout = TIMEOUT_SECONDS

      req = method == :post ? Net::HTTP::Post.new(uri.request_uri) : Net::HTTP::Get.new(uri.request_uri)
      req["Accept"] = "application/json"
      req["Authorization"] = "Bearer #{token}"
      if body
        req["Content-Type"] = "application/json"
        req.body = JSON.generate(body)
      end

      res = http.request(req)
      raise DiscoveryError, "App API HTTP #{res.code}" unless res.is_a?(Net::HTTPSuccess)

      JSON.parse(res.body)
    end

    def parse_and_validate_uri!(raw_url)
      uri = URI.parse(raw_url)
      unless uri.scheme == "https" || (Rails.env.local? && %w[localhost 127.0.0.1].include?(uri.host))
        raise DiscoveryError, "Data API URL must use HTTPS"
      end

      uri
    end
  end
end
