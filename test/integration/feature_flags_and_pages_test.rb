require "test_helper"

class FeatureFlagsAndPagesTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "PulseSocial", slug: "pulse-social", approval_status: "approved", active: true)
    @owner = Agent.create!(email: "owner@pulse.local", name: "Pulse Owner", password: "secure_password_123", role: "admin")
    @owner.ensure_otp_secret!
    @owner.update!(otp_required_for_login: true)
    @member = Agent.create!(email: "member@pulse.local", name: "Pulse Agent", password: "secure_password_123", role: "agent")
    AppMembership.create!(app: @support_app, agent: @owner, role: "admin")
    AppMembership.create!(app: @support_app, agent: @member, role: "agent")
  end

  test "home page shows reviews and served apps without leaking partner help links" do
    get root_url
    assert_response :success
    assert_includes response.body, "Customer Reviews"
    assert_not_includes response.body, help_center_path(app_slug: @support_app.slug)

    get terms_url
    assert_response :success
    assert_includes response.body, "Terms of Service"

    get contact_url
    assert_response :success
    post contact_url, params: { name: "Alex", email: "alex@example.com", topic: "Product Demo", message: "Interested in Growth plan." }
    assert_redirected_to contact_path
  end

  test "app owner can update app details, per-app feature flags, and per-agent feature flags" do
    sign_in_agent(@owner)

    get app_settings_url
    assert_response :success
    assert_includes response.body, "Inbox Alerts"

    patch update_app_setting_url(@support_app), params: {
      name: "PulseSocial Pro",
      allowed_domains_text: "https://pulsesocial.app",
      welcome_text: "Need help?",
      primary_color: "#111318",
      feature_flags: {
        "ai_bot_enabled" => "0",
        "widget_enabled" => "1",
        "email_notifications_enabled" => "0"
      }
    }
    assert_redirected_to app_settings_path(app_id: @support_app.id)

    @support_app.reload
    assert_equal "PulseSocial Pro", @support_app.name
    assert_not @support_app.feature_enabled?(:ai_bot_enabled)
    assert_not @support_app.ai_bot_allowed?
    assert @support_app.feature_enabled?(:widget_enabled)
    assert_not @support_app.feature_enabled?(:email_notifications_enabled)

    patch update_app_agent_setting_url(@support_app, @member), params: {
      active: "0",
      feature_flags: {
        "can_reply" => "0",
        "can_manage_articles" => "1",
        "notifications_enabled" => "0"
      }
    }
    assert_redirected_to app_settings_path(app_id: @support_app.id)

    @member.reload
    assert_not @member.active?
    assert_not @member.feature_enabled?(:can_reply)
    assert @member.feature_enabled?(:can_manage_articles)
    assert_not @member.feature_enabled?(:notifications_enabled)
  end

  private

  def sign_in_agent(agent)
    post session_url, params: { email: agent.email, password: "secure_password_123" }
    follow_redirect!
    totp = ROTP::TOTP.new(agent.otp_secret)
    post two_factor_url, params: { code: totp.now }
    follow_redirect!
  end
end
