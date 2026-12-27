require "test_helper"

class AdminDataToolsTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "XApp", slug: "xapp")
    @platform_admin = PlatformAdmin.create!(
      email: "owner@example.com",
      name: "Platform Owner",
      password: "super_secure_password_123"
    )
    @platform_admin.ensure_otp_secret!
    @platform_admin.update!(otp_required_for_login: true)

    @agent = Agent.create!(app: @support_app, email: "agent@example.com", name: "App Admin", password: "super_secure_password_123", role: "admin")
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: @agent, role: "admin")
  end

  test "only platform admins can register data tools and rotate signing keys" do
    sign_in_agent(@agent)
    get admin_apps_url
    assert_redirected_to root_path

    post admin_app_data_tools_url(@support_app), params: { name: "get_account_status", allowed_fields: "status" }
    assert_redirected_to root_path
    assert_equal 0, DataTool.count

    delete session_url
    sign_in_platform_admin(@platform_admin)

    post rotate_signing_key_admin_app_url(@support_app)
    assert_redirected_to edit_admin_app_path(@support_app)
    assert @support_app.reload.data_api_public_key_pem.present?

    post admin_app_data_tools_url(@support_app), params: {
      name: "get_account_status",
      description: "Read account status",
      allowed_fields: "status, reason_code, since"
    }
    assert_redirected_to edit_admin_app_path(@support_app)
    assert_equal %w[status reason_code since], @support_app.data_tools.find_by!(name: "get_account_status").allowed_fields
  end

  test "platform admin toggle grants and revokes app self-service data tools access" do
    # Default is disabled (fail-closed)
    assert_not @support_app.self_service_data_tools_enabled?

    sign_in_agent(@agent)

    # App admin cannot self-enable the flag via AppSettingsController#update
    patch update_app_setting_url(@support_app), params: {
      name: @support_app.name,
      data_api_base_url: "https://evil.example.com",
      feature_flags: { "self_service_data_tools_enabled" => "1" }
    }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    @support_app.reload
    assert_not @support_app.self_service_data_tools_enabled?
    assert_nil @support_app.data_api_base_url

    # App admin cannot create tools or rotate key while disabled
    post app_data_tools_url(@support_app), params: { name: "blocked_tool", allowed_fields: "count" }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    assert_equal 0, DataTool.count

    post rotate_app_data_api_key_url(@support_app)
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    assert_nil @support_app.reload.data_api_public_key_pem

    get app_settings_url(app_id: @support_app.id)
    assert_response :success
    assert_includes response.body, "Admin Controlled"
    assert_not_includes response.body, "Register Tool"

    # Platform admin enables self-service switch
    delete session_url
    sign_in_platform_admin(@platform_admin)
    patch admin_app_url(@support_app), params: { app: { self_service_data_tools_enabled: "1" } }
    assert_redirected_to edit_admin_app_path(@support_app)
    assert @support_app.reload.self_service_data_tools_enabled?

    # Non-admin agent on the same app is still denied
    member = Agent.create!(app: @support_app, email: "member@example.com", name: "Member", password: "super_secure_password_123", role: "agent")
    member.ensure_otp_secret!
    member.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: member, role: "agent")
    delete admin_logout_url
    sign_in_agent(member)
    post app_data_tools_url(@support_app), params: { name: "member_tool", allowed_fields: "count" }
    assert_redirected_to root_path
    assert_equal 0, DataTool.count

    # App admin can now configure URL, rotate key, register, pause, update access level, and remove tool
    delete session_url
    sign_in_agent(@agent)

    get app_settings_url(app_id: @support_app.id)
    assert_response :success
    assert_includes response.body, "Register Tool"
    assert_includes response.body, "Data API ES256 Signing Key"

    patch update_app_setting_url(@support_app), params: {
      name: @support_app.name,
      data_api_base_url: "https://api.xapp.example/support"
    }
    assert_equal "https://api.xapp.example/support", @support_app.reload.data_api_base_url

    post rotate_app_data_api_key_url(@support_app)
    assert @support_app.reload.data_api_public_key_pem.present?

    post app_data_tools_url(@support_app), params: {
      name: "count_posts_by_city",
      description: "Count posts",
      access_level: "public_catalog",
      protocol: "mcp_http",
      allowed_fields: "city, count"
    }
    tool = @support_app.data_tools.find_by!(name: "count_posts_by_city")
    assert tool.active?
    assert tool.public_catalog?
    assert tool.mcp_http?

    patch app_data_tool_url(@support_app, tool), params: { active: "0", access_level: "user_verified" }
    tool.reload
    assert_not tool.active?
    assert tool.user_verified?

    assert AuditLog.where(app: @support_app, actor_type: "Agent", action: "app.data_tool_created").exists?
    assert AuditLog.where(app: @support_app, actor_type: "Agent", action: "app.data_api_key_rotated").exists?

    delete app_data_tool_url(@support_app, tool)
    assert_nil DataTool.find_by(id: tool.id)

    # Platform admin disables switch again — app admin immediately loses access
    delete session_url
    sign_in_platform_admin(@platform_admin)
    patch admin_app_url(@support_app), params: { app: { self_service_data_tools_enabled: "0" } }
    assert_not @support_app.reload.self_service_data_tools_enabled?

    delete admin_logout_url
    sign_in_agent(@agent)
    post app_data_tools_url(@support_app), params: { name: "reblocked_tool", allowed_fields: "count" }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    assert_equal 0, DataTool.count
  end

  private

  def sign_in_agent(user)
    post session_url, params: { email: user.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(user.otp_secret).now }
  end

  def sign_in_platform_admin(admin)
    post admin_login_url, params: { email: admin.email, password: "super_secure_password_123" }
    post admin_two_factor_url, params: { code: ROTP::TOTP.new(admin.otp_secret).now }
  end
end
