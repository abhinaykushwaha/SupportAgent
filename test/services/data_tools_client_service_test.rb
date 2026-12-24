require "test_helper"

class DataToolsClientServiceTest < ActiveSupport::TestCase
  class MockAppApi
    FAKE_USERS = {
      "user_123" => {
        "status" => "locked",
        "reason_code" => "TOO_MANY_LOGINS",
        "since" => "2026-12-20T10:00:00Z",
        "password_hash" => "super_secret_hash",
        "internal_notes" => "do not leak"
      },
      "user_999" => {
        "status" => "active",
        "reason_code" => nil,
        "since" => "2026-01-01T00:00:00Z"
      }
    }.freeze

    def initialize(app:, fail_mode: false)
      @app = app
      @fail_mode = fail_mode
      @used_jtis = {}
    end

    def call(uri:, token:, body:)
      raise StandardError, "App API 503 Unavailable" if @fail_mode

      public_key = OpenSSL::PKey::EC.new(@app.data_api_public_key_pem)
      claims, = JWT.decode(
        token,
        public_key,
        true,
        {
          algorithm: "ES256",
          iss: "support-system",
          verify_iss: true,
          aud: @app.slug,
          verify_aud: true,
          required_claims: %w[exp sub jti scope]
        }
      )

      raise StandardError, "Token already used (jti replay)" if @used_jtis[claims["jti"]]
      @used_jtis[claims["jti"]] = true

      # Body must never carry user_id; sub comes strictly from signed JWT
      raise StandardError, "Body must not carry user_id" if body.key?(:user_id) || body.key?("user_id")

      user = FAKE_USERS[claims["sub"]]
      return { "ok" => false, "error" => "NOT_FOUND" } unless user

      { "ok" => true, "data" => user }
    end
  end

  setup do
    ec1 = OpenSSL::PKey::EC.generate("prime256v1")
    ec2 = OpenSSL::PKey::EC.generate("prime256v1")

    @app1 = App.create!(
      name: "XApp",
      slug: "xapp",
      data_api_base_url: "https://api.example.com/support/v1",
      data_api_private_key_pem: ec1.to_pem,
      data_api_public_key_pem: ec1.public_to_pem
    )
    @app2 = App.create!(
      name: "OtherApp",
      slug: "otherapp",
      data_api_base_url: "https://other.example.com/support/v1",
      data_api_private_key_pem: ec2.to_pem,
      data_api_public_key_pem: ec2.public_to_pem
    )

    @tool = DataTool.create!(
      app: @app1,
      name: "get_account_status",
      description: "Read account status",
      allowed_fields: %w[status reason_code since]
    )

    @verified_contact = Contact.create!(app: @app1, external_user_id: "user_123", verified: true, locale: "en")
    @unverified_contact = Contact.create!(app: @app1, external_user_id: "user_unverified", verified: false, locale: "en")
    @other_app_contact = Contact.create!(app: @app2, external_user_id: "user_123", verified: true, locale: "en")
  end

  test "returns allowlisted fields for verified user and strips extra fields" do
    mock_api = MockAppApi.new(app: @app1)
    client = DataTools::ClientService.new(http_client: mock_api, cache: ActiveSupport::Cache::MemoryStore.new)

    result = client.call(
      app: @app1,
      contact: @verified_contact,
      tool_name: "get_account_status",
      params: { "injected_user_id" => "user_999" }
    )

    assert result[:ok]
    assert_equal({ "status" => "locked", "reason_code" => "TOO_MANY_LOGINS", "since" => "2026-12-20T10:00:00Z" }, result[:data])
    assert_not result[:data].key?("password_hash")
    assert_not result[:data].key?("internal_notes")
  end

  test "blocks unverified user and cross-app contact" do
    mock_api = MockAppApi.new(app: @app1)
    client = DataTools::ClientService.new(http_client: mock_api, cache: ActiveSupport::Cache::MemoryStore.new)

    assert_raises(DataTools::ClientService::UnverifiedUserError) do
      client.call(app: @app1, contact: @unverified_contact, tool_name: "get_account_status")
    end

    assert_raises(DataTools::ClientService::UnverifiedUserError) do
      client.call(app: @app1, contact: @other_app_contact, tool_name: "get_account_status")
    end
  end

  test "rejects expired and reused tokens on app API" do
    mock_api = MockAppApi.new(app: @app1)
    now = Time.current.to_i
    ec = OpenSSL::PKey::EC.new(@app1.data_api_private_key_pem)

    expired_token = JWT.encode(
      { iss: "support-system", aud: "xapp", sub: "user_123", scope: "get_account_status", jti: "j1", iat: now - 120, exp: now - 60 },
      ec, "ES256"
    )
    assert_raises(JWT::ExpiredSignature) do
      mock_api.call(uri: URI("https://api.example.com"), token: expired_token, body: {})
    end

    valid_token = JWT.encode(
      { iss: "support-system", aud: "xapp", sub: "user_123", scope: "get_account_status", jti: "j2", iat: now, exp: now + 60 },
      ec, "ES256"
    )
    first = mock_api.call(uri: URI("https://api.example.com"), token: valid_token, body: {})
    assert first["ok"]

    assert_raises(StandardError) do
      mock_api.call(uri: URI("https://api.example.com"), token: valid_token, body: {})
    end
  end

  test "raises ToolCallError when app API fails so conversation can hand off" do
    mock_api = MockAppApi.new(app: @app1, fail_mode: true)
    client = DataTools::ClientService.new(http_client: mock_api, cache: ActiveSupport::Cache::MemoryStore.new)

    assert_raises(DataTools::ClientService::ToolCallError) do
      client.call(app: @app1, contact: @verified_contact, tool_name: "get_account_status")
    end
  end
end
