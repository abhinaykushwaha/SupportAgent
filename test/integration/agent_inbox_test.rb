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

  test "agent inbox always shows pagination footer and supports whitelisted per_page" do
    # Single page (1 conversation) still renders footer, range, and per-page selector
    get conversations_url
    assert_response :success
    assert_includes response.body, 'aria-label="Pagination"'
    assert_includes response.body, "Showing"
    assert_includes response.body, "1–1"
    assert_includes response.body, "1 total"
    assert_includes response.body, 'aria-label="Rows per page"'

    # Create 12 more conversations (13 total) to test pagination across pages with per_page=10
    12.times do |i|
      Conversation.create!(
        app: @support_app,
        contact: @contact,
        status: "open",
        priority: "normal",
        channel: "widget",
        subject: "Paged chat #{i + 1}",
        last_message_at: (i + 1).minutes.ago
      )
    end

    get conversations_url, params: { per_page: 10, page: 1 }
    assert_response :success
    assert_includes response.body, "1–10"
    assert_includes response.body, "13 total"
    assert_includes response.body, "Page"
    assert_includes response.body, "Next →"

    get conversations_url, params: { per_page: 10, page: 2 }
    assert_response :success
    assert_includes response.body, "11–13"
    assert_includes response.body, "13 total"
    assert_includes response.body, "← Previous"

    # Invalid per_page falls back safely to default 25
    get conversations_url, params: { per_page: 9999 }
    assert_response :success
    assert_includes response.body, "1–13"
  end

  test "conversation detail page renders clear thread, quick actions, and circular toast icon" do
    Message.create!(app: @support_app, conversation: @conv, sender_type: "bot", body: "AI draft response")
    Message.create!(app: @support_app, conversation: @conv, sender_type: "system", body: "Conversation escalated to human")

    get conversation_url(@conv)
    assert_response :success
    assert_includes response.body, "Conversation Thread"
    assert_includes response.body, "Public Reply"
    assert_includes response.body, "Visible to customer"
    assert_includes response.body, "Private Notes"
    assert_includes response.body, "Team only — hidden from customer"
    assert_includes response.body, "Ticket Controls"
    assert_includes response.body, "Assign to me"
    assert_includes response.body, "Mark Resolved"
    assert_includes response.body, "AI Assistant · Bot"
    assert_includes response.body, "Conversation escalated to human"

    patch conversation_url(@conv), params: { status: "resolved" }
    follow_redirect!
    assert_response :success
    assert_includes response.body, "rounded-full border"
    assert_includes response.body, "Reopen"
  end

  private

  def sign_in_agent(agent)
    post session_url, params: { email: agent.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(agent.otp_secret).now }
  end
end
