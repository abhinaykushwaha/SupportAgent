require "test_helper"

class FeatureFlagsAndPagesTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "PulseSocial", slug: "pulse-social", approval_status: "approved", active: true)
    @owner = Agent.create!(app: @support_app, email: "owner@pulse.local", name: "Pulse Owner", password: "secure_password_123", role: "admin")
    @owner.ensure_otp_secret!
    @owner.update!(otp_required_for_login: true)
    @member = Agent.create!(app: @support_app, email: "member@pulse.local", name: "Pulse Agent", password: "secure_password_123", role: "agent")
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

    # Default widget branding falls back to current #0f172a theme and system font
    assert_equal "#0f172a", @support_app.widget_primary_color
    assert_equal "system", @support_app.widget_font_family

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
    assert_equal "#111318", @support_app.widget_primary_color

    # App owner updates widget theme color and font family
    patch update_app_setting_url(@support_app), params: {
      name: "PulseSocial Pro",
      primary_color: "#2563EB",
      font_family: "dm_sans"
    }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    @support_app.reload
    assert_equal "#2563EB", @support_app.widget_primary_color
    assert_equal "dm_sans", @support_app.widget_font_family

    get widget_url(app: @support_app.slug)
    assert_response :success
    assert_includes response.body, 'data-widget-accent-value="#2563EB"'
    assert_includes response.body, "widget-font-dm_sans"
    assert_includes response.body, "fonts.googleapis.com/css2?family=DM+Sans"

    # Invalid hex color or unsupported font family rejected
    patch update_app_setting_url(@support_app), params: { primary_color: "not-a-color" }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    assert_equal "#2563EB", @support_app.reload.widget_primary_color

    patch update_app_setting_url(@support_app), params: { font_family: "comic_sans" }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    assert_equal "dm_sans", @support_app.reload.widget_font_family

    # Clearing theme color resets to default #0f172a
    patch update_app_setting_url(@support_app), params: { primary_color: "", font_family: "" }
    assert_redirected_to app_settings_path(app_id: @support_app.id)
    assert_equal "#0f172a", @support_app.reload.widget_primary_color
    assert_equal "system", @support_app.widget_font_family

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

  test "app owner can generate ES256 widget signing keypair shown only once" do
    other_app = App.create!(name: "OtherSocial", slug: "other-social", approval_status: "approved", active: true)
    sign_in_agent(@owner)

    post generate_widget_signing_key_app_setting_url(@support_app)
    assert_response :success
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_includes response.body, "One-Time Private Key"
    assert_includes response.body, "BEGIN EC PRIVATE KEY"

    @support_app.reload
    assert_includes @support_app.signing_public_key.to_s, "BEGIN PUBLIC KEY"

    match = response.body.match(/(-----BEGIN EC PRIVATE KEY-----.*?-----END EC PRIVATE KEY-----)/m)
    assert match, "Expected generated EC private key PEM in response"
    private_pem = CGI.unescapeHTML(match[1])
    ec_private = OpenSSL::PKey::EC.new(private_pem)
    assert_equal @support_app.signing_public_key.strip, ec_private.public_to_pem.strip

    # Returned private key signs a valid JWT accepted by VerifyTokenService
    token = JWT.encode(
      { sub: "user_42", app_id: @support_app.slug, iat: Time.current.to_i, exp: 5.minutes.from_now.to_i },
      ec_private,
      "ES256"
    )
    verified = WidgetAuth::VerifyTokenService.new(app_slug: @support_app.slug, token: token).call
    assert_equal "user_42", verified[:contact].external_user_id

    # Private key is never persisted and never shown again on refresh
    assert_not_includes @support_app.attributes.values.compact.join("\n"), "PRIVATE KEY"
    assert AuditLog.exists?(app: @support_app, action: "app.widget_key_generated", actor_id: @owner.id)

    get app_settings_url(app_id: @support_app.id)
    assert_response :success
    assert_not_includes response.body, "One-Time Private Key"
    assert_not_includes response.body, "BEGIN EC PRIVATE KEY"

    # Cross-app isolation
    post generate_widget_signing_key_app_setting_url(other_app)
    assert_response :not_found
    assert_nil other_app.reload.signing_public_key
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
