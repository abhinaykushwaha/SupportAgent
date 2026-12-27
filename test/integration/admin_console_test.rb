require "test_helper"

class AdminConsoleTest < ActionDispatch::IntegrationTest
  setup do
    Plan.seed_defaults!
    @platform_admin = PlatformAdmin.create!(
      email: "owner@example.com",
      name: "Owner",
      password: "super_secure_password_123"
    )
    @platform_admin.ensure_otp_secret!
    @platform_admin.update!(otp_required_for_login: true)

    @app1 = App.create!(name: "App One", slug: "app-one")
    @app2 = App.create!(name: "App Two", slug: "app-two")
    @app_owner = Agent.create!(app: @app1, email: "app1owner@example.com", name: "App1 Owner", password: "super_secure_password_123", role: "admin")
    @app_owner.ensure_otp_secret!
    @app_owner.update!(otp_required_for_login: true)
    AppMembership.create!(app: @app1, agent: @app_owner, role: "admin")
  end

  test "customer app admin cannot access platform admin console or other apps" do
    post session_url, params: { email: @app_owner.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(@app_owner.otp_secret).now }

    get admin_root_url
    assert_redirected_to root_path

    get admin_audit_logs_url
    assert_redirected_to root_path

    # Can access own app settings, never app2
    get app_settings_url
    assert_response :success
    assert_includes response.body, "App One"
    assert_not_includes response.body, "App Two"
  end

  test "public app registration requires privacy policy and platform admin approval" do
    # Missing privacy acceptance fails
    post register_url, params: {
      plan_id: Plan.find_by!(slug: "growth").id,
      app_name: "New App",
      app_slug: "new-app",
      allowed_domains_text: "https://newapp.example.com",
      owner_name: "Founder",
      owner_email: "founder@newapp.example.com",
      password: "super_secure_password_123"
    }
    assert_response :unprocessable_entity
    assert_nil App.find_by(slug: "new-app")

    # Valid registration creates pending, inactive app
    post register_url, params: {
      plan_id: Plan.find_by!(slug: "growth").id,
      app_name: "New App",
      app_slug: "new-app",
      allowed_domains_text: "https://newapp.example.com",
      owner_name: "Founder",
      owner_email: "founder@newapp.example.com",
      password: "super_secure_password_123",
      accept_terms: "1"
    }
    assert_response :created

    pending_app = App.find_by!(slug: "new-app")
    assert_equal "pending", pending_app.approval_status
    assert_not pending_app.active?
    assert_not_nil pending_app.terms_accepted_at
    assert_equal "2026-12", pending_app.privacy_policy_version

    # Widget is blocked while pending
    get widget_url(app: "new-app")
    assert_response :not_found

    # Owner cannot sign in while app is pending approval
    post session_url, params: { email: "founder@newapp.example.com", password: "super_secure_password_123" }
    assert_response :forbidden
    assert_includes response.body, "pending Platform Admin approval"

    # Platform Admin signs in via /admin/login + 2FA and approves
    post admin_login_url, params: { email: @platform_admin.email, password: "super_secure_password_123" }
    post admin_two_factor_url, params: { code: ROTP::TOTP.new(@platform_admin.otp_secret).now }

    get admin_root_url
    assert_response :success
    assert_includes response.body, "Pending App Registrations"

    post approve_admin_app_url(pending_app)
    assert_redirected_to admin_root_path
    assert pending_app.reload.approved?

    # Widget now works
    get widget_url(app: "new-app")
    assert_response :success
  end

  test "enforces starter plan quotas on AI bot and data tools" do
    starter = Plan.find_by!(slug: "starter")
    @app1.update!(plan: starter)

    contact = Contact.create!(app: @app1, external_user_id: "u_starter", verified: true, locale: "en")
    conv = Conversation.create!(app: @app1, contact: contact, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @app1, conversation: conv, sender_type: "contact", sender_id: contact.id, body: "How do I post?")

    assert_equal :handed_off, Ai::ReplyService.new.call(conv)
    assert_equal "plan_human_only", conv.tags.last.name.tr("-", "_")

    assert_raises(DataTools::ClientService::ToolCallError) do
      DataTools::ClientService.new.call(app: @app1, contact: contact, tool_name: "get_account_status")
    end
  end

  test "platform admin can create and edit plans" do
    post admin_login_url, params: { email: @platform_admin.email, password: "super_secure_password_123" }
    post admin_two_factor_url, params: { code: ROTP::TOTP.new(@platform_admin.otp_secret).now }

    growth = Plan.find_by!(slug: "growth")
    get edit_admin_plan_url(growth)
    assert_response :success

    patch admin_plan_url(growth), params: {
      plan: {
        name: "Growth Pro",
        price_monthly_inr: 1999,
        max_agents: 25,
        max_monthly_conversations: 25_000,
        ai_bot_enabled: true,
        data_tools_enabled: true
      }
    }
    assert_redirected_to admin_plans_path
    growth.reload
    assert_equal "Growth Pro", growth.name
    assert_equal 1999, growth.price_monthly_inr
    assert_equal 25, growth.max_agents

    # Admin can assign/change an app's plan without charging
    starter = Plan.find_by!(slug: "starter")
    @app1.update!(plan: starter)
    assert_not @app1.ai_bot_allowed?

    patch admin_app_url(@app1), params: { app: { plan_id: growth.id } }
    assert_redirected_to edit_admin_app_path(@app1)
    assert_equal growth.id, @app1.reload.plan_id
    assert @app1.ai_bot_allowed?

    get admin_apps_url
    assert_response :success
    assert_includes response.body, "App One"

    get admin_audit_logs_url
    assert_response :success
  end

  test "platform admin can generate ES256 widget signing keypair shown only once" do
    post admin_login_url, params: { email: @platform_admin.email, password: "super_secure_password_123" }
    post admin_two_factor_url, params: { code: ROTP::TOTP.new(@platform_admin.otp_secret).now }

    post generate_widget_signing_key_admin_app_url(@app1)
    assert_response :success
    assert_equal "no-store", response.headers["Cache-Control"]
    assert_includes response.body, "One-Time Private Key"
    assert_includes response.body, "BEGIN EC PRIVATE KEY"

    @app1.reload
    assert_includes @app1.signing_public_key.to_s, "BEGIN PUBLIC KEY"
    assert AuditLog.exists?(app: @app1, action: "admin.app_widget_key_generated", actor_id: @platform_admin.id)

    # Refresh does not expose private key again
    get edit_admin_app_url(@app1)
    assert_response :success
    assert_not_includes response.body, "One-Time Private Key"
    assert_not_includes response.body, "BEGIN EC PRIVATE KEY"
  end
end
