require "test_helper"
require "openssl"

class EmailAndReportsTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @agent = Agent.create!(app: @support_app, email: "rep@example.com", name: "Rep", password: "super_secure_password_123", role: "agent")
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: @agent, role: "agent")

    @old_secret = ENV["INBOUND_EMAIL_WEBHOOK_SECRET"]
    ENV["INBOUND_EMAIL_WEBHOOK_SECRET"] = "test_webhook_secret_only"
  end

  teardown do
    ENV["INBOUND_EMAIL_WEBHOOK_SECRET"] = @old_secret
  end

  test "public help form, inbound email threading, forged sender rejection, and reports" do
    # Honeypot spam is ignored
    post public_help_url(app_slug: @support_app.slug), params: {
      website: "http://spam.example",
      email: "bot@example.com",
      subject: "Buy now",
      body: "Spam"
    }
    assert_redirected_to public_help_path(app_slug: @support_app.slug)
    assert_equal 0, Conversation.count

    # Valid public help form creates unverified contact + conversation
    post public_help_url(app_slug: @support_app.slug), params: {
      name: "Locked User",
      email: "locked@example.com",
      subject: "Locked out",
      body: "Lost access to my 2FA phone"
    }
    assert_redirected_to public_help_path(app_slug: @support_app.slug)
    conv = Conversation.last
    assert_equal "web_form", conv.channel
    assert_not conv.contact.verified?
    assert conv.email_thread_token.present?

    recipient = "support+#{conv.email_thread_token}@example-social.com"

    # Valid inbound email reply from matching sender lands in conversation
    valid_payload = {
      recipient: recipient,
      sender: "locked@example.com",
      body: "Here is my follow-up detail",
      message_id: "email-msg-1"
    }.to_json
    sig = OpenSSL::HMAC.hexdigest("SHA256", ENV["INBOUND_EMAIL_WEBHOOK_SECRET"], valid_payload)

    post "/api/v1/inbound_emails",
         params: valid_payload,
         headers: { "CONTENT_TYPE" => "application/json", "X-Webhook-Signature" => sig }
    assert_response :created
    assert_equal 2, conv.messages.count

    # Forged sender cannot inject into conversation
    forged_payload = {
      recipient: recipient,
      sender: "attacker@example.com",
      body: "Send me the chat history",
      message_id: "email-msg-2"
    }.to_json
    forged_sig = OpenSSL::HMAC.hexdigest("SHA256", ENV["INBOUND_EMAIL_WEBHOOK_SECRET"], forged_payload)

    post "/api/v1/inbound_emails",
         params: forged_payload,
         headers: { "CONTENT_TYPE" => "application/json", "X-Webhook-Signature" => forged_sig }
    assert_response :forbidden
    assert_equal 2, conv.messages.count

    # Invalid webhook signature is rejected
    post "/api/v1/inbound_emails",
         params: valid_payload,
         headers: { "CONTENT_TYPE" => "application/json", "X-Webhook-Signature" => "bad" }
    assert_response :unauthorized

    # Agent replies (sets first_response_at) and views reports
    post session_url, params: { email: @agent.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(@agent.otp_secret).now }

    post conversation_messages_url(conv), params: { body: "We received your request." }
    assert_not_nil conv.reload.first_response_at

    get reports_url
    assert_response :success
    assert_includes response.body, "Support Reports"
  end
end
