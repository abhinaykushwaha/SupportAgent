require "test_helper"

class DataToolsMcpAndDiscoveryTest < ActiveSupport::TestCase
  setup do
    @ec = OpenSSL::PKey::EC.generate("prime256v1")
    @app = App.create!(
      name: "Vindhya Demo",
      slug: "vindhya-demo",
      data_api_base_url: "https://api.vindhyademo.example/support/v1",
      data_api_private_key_pem: @ec.to_pem,
      data_api_public_key_pem: @ec.public_to_pem
    )
    @public_tool = DataTool.create!(
      app: @app,
      name: "count_properties_by_city",
      description: "Count active properties in a city",
      access_level: "public_catalog",
      protocol: "rest_v1",
      input_schema: {
        "type" => "object",
        "properties" => { "city" => { "type" => "string" } },
        "required" => [ "city" ]
      },
      allowed_fields: %w[city count],
      active: true
    )
    @mcp_tool = DataTool.create!(
      app: @app,
      name: "mcp_city_stats",
      description: "MCP city stats",
      access_level: "public_catalog",
      protocol: "mcp_http",
      input_schema: {
        "type" => "object",
        "properties" => { "city" => { "type" => "string" } },
        "required" => [ "city" ]
      },
      allowed_fields: %w[city count],
      active: true
    )
    @guest = Contact.create!(app: @app, verified: false, locale: "en")
    @other_app = App.create!(name: "Other", slug: "other-demo")
    @other_contact = Contact.create!(app: @other_app, external_user_id: "u_1", verified: true, locale: "en")
  end

  test "public_catalog REST tool runs for unverified guest with public_catalog sub and strips extra fields" do
    captured = {}
    mock = lambda do |uri:, token:, body:|
      claims, = JWT.decode(token, OpenSSL::PKey::EC.new(@app.data_api_public_key_pem), true, algorithm: "ES256")
      captured[:claims] = claims
      captured[:body] = body
      { "ok" => true, "data" => { "city" => body[:params]["city"], "count" => 14, "secret_admin_note" => "strip me" } }
    end

    client = DataTools::ClientService.new(http_client: mock, cache: ActiveSupport::Cache::MemoryStore.new)
    res = client.call(app: @app, contact: @guest, tool_name: "count_properties_by_city", params: { "city" => "Satna", "user_id" => "hack" })

    assert res[:ok]
    assert_equal({ "city" => "Satna", "count" => 14 }, res[:data])
    assert_equal "public_catalog", captured[:claims]["sub"]
    assert_equal({ "city" => "Satna" }, captured[:body][:params])
  end

  test "public_catalog tool still blocks cross-app contact" do
    client = DataTools::ClientService.new(cache: ActiveSupport::Cache::MemoryStore.new)
    assert_raises(DataTools::ClientService::UnverifiedUserError) do
      client.call(app: @app, contact: @other_contact, tool_name: "count_properties_by_city", params: { "city" => "Rewa" })
    end
  end

  test "validates required input_schema params before HTTP call" do
    called = false
    mock = ->(**_) { called = true; { "ok" => true, "data" => {} } }
    client = DataTools::ClientService.new(http_client: mock, cache: ActiveSupport::Cache::MemoryStore.new)

    assert_raises(DataTools::ClientService::ToolCallError) do
      client.call(app: @app, contact: @guest, tool_name: "count_properties_by_city", params: {})
    end
    refute called
  end

  test "mcp_http tool handles structuredContent and JSON text content, rejects isError" do
    structured_mock = lambda do |uri:, token:, body:|
      assert_equal "tools/call", body[:method]
      assert_equal "mcp_city_stats", body[:params][:name]
      { "jsonrpc" => "2.0", "id" => body[:id], "result" => { "structuredContent" => { "city" => "Rewa", "count" => 21, "internal" => "x" } } }
    end
    res = DataTools::ClientService.new(http_client: structured_mock, cache: ActiveSupport::Cache::MemoryStore.new)
      .call(app: @app, contact: @guest, tool_name: "mcp_city_stats", params: { "city" => "Rewa" })
    assert_equal({ "city" => "Rewa", "count" => 21 }, res[:data])

    text_mock = lambda do |body:, **_|
      { "jsonrpc" => "2.0", "id" => body[:id], "result" => { "content" => [ { "type" => "text", "text" => '{"city":"Satna","count":9}' } ] } }
    end
    res2 = DataTools::ClientService.new(http_client: text_mock, cache: ActiveSupport::Cache::MemoryStore.new)
      .call(app: @app, contact: @guest, tool_name: "mcp_city_stats", params: { "city" => "Satna" })
    assert_equal({ "city" => "Satna", "count" => 9 }, res2[:data])

    err_mock = lambda do |body:, **_|
      { "jsonrpc" => "2.0", "id" => body[:id], "result" => { "isError" => true, "content" => [ { "type" => "text", "text" => "boom" } ] } }
    end
    assert_raises(DataTools::ClientService::ToolCallError) do
      DataTools::ClientService.new(http_client: err_mock, cache: ActiveSupport::Cache::MemoryStore.new)
        .call(app: @app, contact: @guest, tool_name: "mcp_city_stats", params: { "city" => "Satna" })
    end
  end

  test "discovery imports REST and MCP tools as inactive user_verified pending admin approval" do
    rest_mock = lambda do |method:, **_|
      assert_equal :get, method
      {
        "tools" => [
          {
            "name" => "list_localities",
            "description" => "List localities in a city",
            "access_level" => "public_catalog",
            "allowed_fields" => %w[city localities],
            "input_schema" => { "type" => "object", "properties" => { "city" => { "type" => "string" } } }
          }
        ]
      }
    end

    summary = DataTools::DiscoveryService.new(http_client: rest_mock).call(app: @app, protocol: "rest_v1")
    assert_equal 1, summary[:created]

    discovered = @app.data_tools.find_by!(name: "list_localities")
    refute discovered.active?
    assert_equal "user_verified", discovered.access_level
    assert_equal %w[city localities], discovered.allowed_fields

    mcp_mock = lambda do |method:, body:, **_|
      assert_equal :post, method
      assert_equal "tools/list", body[:method]
      {
        "jsonrpc" => "2.0",
        "id" => body[:id],
        "result" => {
          "tools" => [
            {
              "name" => "get_office_hours",
              "description" => "Return office hours",
              "inputSchema" => { "type" => "object", "properties" => {} },
              "fields" => %w[hours]
            }
          ]
        }
      }
    end

    summary2 = DataTools::DiscoveryService.new(http_client: mcp_mock).call(app: @app, protocol: "mcp_http")
    assert_equal 1, summary2[:created]
    mcp_discovered = @app.data_tools.find_by!(name: "get_office_hours")
    refute mcp_discovered.active?
    assert_equal "mcp_http", mcp_discovered.protocol
  end

  test "test_call returns latency and logs data_tool.tested audit entry" do
    admin = PlatformAdmin.create!(name: "Test Owner", email: "owner_test@example.com", password: "SuperSecretPassword123!")
    mock = ->(body:, **_) { { "ok" => true, "data" => { "city" => "Rewa", "count" => 7, "extra" => 1 } } }

    res = DataTools::ClientService.new(http_client: mock, cache: ActiveSupport::Cache::MemoryStore.new)
      .test_call(app: @app, tool: @public_tool, admin: admin, params: { "city" => "Rewa" })

    assert res[:ok]
    assert_equal({ "city" => "Rewa", "count" => 7 }, res[:data])
    assert_kind_of Integer, res[:latency_ms]
    assert AuditLog.exists?(app_id: @app.id, action: "data_tool.tested", target_id: @public_tool.id)
  end

  test "rejects unsafe endpoint_path traversal" do
    bad = @app.data_tools.build(name: "bad_tool", endpoint_path: "/tools/../../secret", allowed_fields: [ "x" ])
    refute bad.valid?
  end
end
