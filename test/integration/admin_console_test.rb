require "test_helper"

class AdminConsoleTest < ActionDispatch::IntegrationTest
  setup do
    @admin = Agent.create!(email: "owner@example.com", name: "Owner", password: "super_secure_password_123", role: "admin")
    @admin.ensure_otp_secret!
    @admin.update!(otp_required_for_login: true)

    @agent = Agent.create!(email: "staff@example.com", name: "Staff", password: "super_secure_password_123", role: "agent")
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
  end

  test "non-admin cannot access admin dashboard or audit logs" do
    sign_in(@agent)

    get admin_root_url
    assert_redirected_to root_path

    get admin_audit_logs_url
    assert_redirected_to root_path
  end

  test "owner admin can view dashboard, register app with domains and branding, assign agent, and view audit logs" do
    sign_in(@admin)

    get admin_root_url
    assert_response :success
    assert_includes response.body, "Owner &amp; Admin Console"

    post admin_apps_url, params: {
      app: {
        name: "My Social App",
        slug: "my-social-app",
        allowed_domains_text: "http://localhost:3001\nhttps://mysocial.example.com",
        welcome_text: "Welcome!",
        primary_color: "#111318",
        active: true
      }
    }

    created_app = App.find_by!(slug: "my-social-app")
    assert_redirected_to edit_admin_app_path(created_app)
    assert_equal [ "http://localhost:3001", "https://mysocial.example.com" ], created_app.allowed_domains
    assert_equal "Welcome!", created_app.branding["welcome_text"]

    post admin_app_memberships_url(created_app), params: { agent_id: @agent.id }
    assert_redirected_to edit_admin_app_path(created_app)
    assert created_app.agents.include?(@agent)

    get admin_audit_logs_url
    assert_response :success
    assert_includes response.body, "admin.app_created"
    assert_includes response.body, "admin.membership_added"
  end

  private

  def sign_in(user)
    post session_url, params: { email: user.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(user.otp_secret).now }
  end
end
