require "test_helper"

class PermissionsAndAuthTest < ActionDispatch::IntegrationTest
  setup do
    @app1 = App.create!(name: "App One", slug: "app-one")
    @app2 = App.create!(name: "App Two", slug: "app-two")

    @agent1 = Agent.create!(
      email: "agent1@example.com",
      name: "Agent One",
      password: "super_secure_password_123",
      role: "agent"
    )
    @agent1.ensure_otp_secret!
    @agent1.update!(otp_required_for_login: true)
    AppMembership.create!(app: @app1, agent: @agent1, role: "agent")

    @contact1 = Contact.create!(app: @app1, external_user_id: "u1", locale: "en")
    @contact2 = Contact.create!(app: @app2, external_user_id: "u2", locale: "en")

    @conv1 = Conversation.create!(app: @app1, contact: @contact1, status: "open", priority: "normal", channel: "widget")
    @conv2 = Conversation.create!(app: @app2, contact: @contact2, status: "open", priority: "normal", channel: "widget")
  end

  test "redirects unauthenticated requests to sign in" do
    get conversations_url
    assert_redirected_to new_session_path
  end

  test "agent signs in with 2FA and cannot access another app's conversation or admin invites" do
    post session_url, params: { email: @agent1.email, password: "super_secure_password_123" }
    assert_redirected_to new_two_factor_path

    # Cannot skip 2FA
    get conversations_url
    assert_redirected_to new_two_factor_path

    # Verify TOTP
    code = ROTP::TOTP.new(@agent1.otp_secret).now
    post two_factor_url, params: { code: code }
    assert_redirected_to conversations_path

    # Can view own app conversation
    get conversation_url(@conv1)
    assert_response :success

    # Cannot view other app's conversation
    get conversation_url(@conv2)
    assert_redirected_to root_path

    # Non-admin cannot access invites
    get new_invite_url
    assert_redirected_to root_path
  end

  test "widget session API rejects invalid token" do
    post api_v1_widget_sessions_url, params: { app_slug: @app1.slug, token: "invalid" }, as: :json
    assert_response :unauthorized
  end
end
