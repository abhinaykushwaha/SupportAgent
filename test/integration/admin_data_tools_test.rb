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

    @agent = Agent.create!(email: "agent@example.com", name: "App Admin", password: "super_secure_password_123", role: "admin")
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
