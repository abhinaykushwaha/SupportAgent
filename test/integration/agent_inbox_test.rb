require "test_helper"

class AgentInboxTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @other_app = App.create!(name: "Other App", slug: "other-app")

    @agent = Agent.create!(
      email: "inbox@example.com",
      name: "Inbox Agent",
      password: "super_secure_password_123",
      role: "agent"
    )
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: @agent, role: "agent")

    @contact = Contact.create!(app: @support_app, external_user_id: "u1", name: "Fake Priya", email: "priya@example.com", locale: "en")
    @other_contact = Contact.create!(app: @other_app, external_user_id: "u2", name: "Fake Other", locale: "en")

    @conv = Conversation.create!(app: @support_app, contact: @contact, status: "open", priority: "normal", channel: "widget", subject: "Login help", last_message_at: Time.current)
    @other_conv = Conversation.create!(app: @other_app, contact: @other_contact, status: "open", priority: "high", channel: "widget", subject: "Secret other app")
    Message.create!(app: @support_app, conversation: @conv, sender_type: "contact", sender_id: @contact.id, body: "Cannot find privacy setting")

    sign_in_agent(@agent)
  end

  test "search, reply, assign, note, tag, saved reply, and resolve" do
    # Search scoped to authorized app
    get conversations_url, params: { q: "privacy" }
    assert_response :success
    assert_includes response.body, @conv.chat_number
    assert_not_includes response.body, "Secret other app"

    # Reply
    post conversation_messages_url(@conv), params: { body: "Check Settings > Privacy." }
    assert_redirected_to conversation_path(@conv)
    assert_equal 2, @conv.messages.count

    # Private note
    post conversation_notes_url(@conv), params: { body: "Verified user via widget session." }
    assert_redirected_to conversation_path(@conv)
    assert_equal 1, @conv.notes.count

    # Tag
    post conversation_tags_url(@conv), params: { name: "privacy-help" }
    assert_redirected_to conversation_path(@conv)
    assert_includes @conv.tags.reload.pluck(:name), "privacy-help"

    # Assign and resolve
    patch conversation_url(@conv), params: { assigned_agent_id: @agent.id, status: "resolved", priority: "high" }
    assert_redirected_to conversation_path(@conv)
    @conv.reload
    assert_equal @agent.id, @conv.assigned_agent_id
    assert_equal "resolved", @conv.status
    assert_equal "high", @conv.priority
    assert_not_nil @conv.resolved_at

    # Saved reply
    post saved_replies_url, params: { app_id: @support_app.id, title: "Privacy Guide", shortcut: "privacy", body: "Visit Settings > Privacy." }
    assert_redirected_to saved_replies_path
    assert_equal 1, SavedReply.for_app(@support_app.id).count
  end

  private

  def sign_in_agent(agent)
    post session_url, params: { email: agent.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(agent.otp_secret).now }
  end
end
