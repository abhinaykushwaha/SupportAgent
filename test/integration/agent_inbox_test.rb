require "test_helper"

class AgentInboxTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @other_app = App.create!(name: "Other App", slug: "other-app")

    @agent = Agent.create!(
      app: @support_app,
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
    Message.create!(app: @support_app, conversation: @conv, sender_type: "bot", body: "Click **Post Property**.\nSee /help/vindhyaspaces/list-a-property <script>alert(1)</script>")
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
    assert_includes response.body, '<strong class="font-semibold text-white">Post Property</strong>'
    assert_includes response.body, 'href="/help/vindhyaspaces/list-a-property"'
    assert_includes response.body, "Open Help Article →"
    assert_not_includes response.body, "<script>alert(1)</script>"
    assert_includes response.body, "&lt;script&gt;alert(1)&lt;/script&gt;"
    assert_includes response.body, "Conversation escalated to human"

    patch conversation_url(@conv), params: { status: "resolved" }
    follow_redirect!
    assert_response :success
    assert_includes response.body, "rounded-full border"
    assert_includes response.body, "Reopen"
  end

  test "conversation actions respond with turbo streams without redirecting" do
    # Add private note via Turbo Stream
    post conversation_notes_url(@conv), params: { body: "Turbo note body" }, as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'action="append" target="conversation_notes"'
    assert_includes response.body, "Turbo note body"
    assert_includes response.body, 'target="notes_count"'
    assert_includes response.body, "Private note added."

    # Send reply via Turbo Stream
    post conversation_messages_url(@conv), params: { body: "Turbo reply text" }, as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'action="append" target="conversation_messages"'
    assert_includes response.body, "Turbo reply text"
    assert_includes response.body, "data-message-id="
    assert_includes response.body, "Reply sent."

    # Add tag via Turbo Stream
    post conversation_tags_url(@conv), params: { name: "turbo-tag" }, as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'action="append" target="conversation_tags"'
    assert_includes response.body, "turbo-tag"

    # Remove tag via Turbo Stream
    tag = Tag.for_app(@support_app.id).find_by!(name: "turbo-tag")
    delete conversation_tag_url(@conv, tag), as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, %(action="remove" target="tag_#{tag.id}")
    assert_includes response.body, 'id="tags_empty_state"'

    # Update conversation status via Turbo Stream
    patch conversation_url(@conv), params: { status: "resolved", assigned_agent_id: @agent.id }, as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'action="replace" target="conversation_header"'
    assert_includes response.body, 'action="replace" target="conversation_controls"'
    assert_includes response.body, "Conversation updated."
  end

  test "shows LIVE badge only when customer is present and highlights unread conversations" do
    Conversations::PresenceTracker.clear_all!
    read_conv = Conversation.create!(
      app: @support_app,
      contact: @contact,
      status: "open",
      priority: "normal",
      channel: "widget",
      subject: "Already read chat",
      last_message_at: 2.minutes.ago
    )
    Message.create!(app: @support_app, conversation: read_conv, sender_type: "contact", sender_id: @contact.id, body: "Thanks!", read_at: Time.current)

    # Inbox list highlights @conv (unread), not read_conv, and hides LIVE when offline
    get conversations_url
    assert_response :success
    assert_includes response.body, "Unread Messages"
    assert_includes response.body, 'data-conversation-id="' + @conv.id.to_s + '" data-unread="true"'
    assert_includes response.body, 'data-conversation-id="' + read_conv.id.to_s + '" data-unread="false"'
    assert_includes response.body, "1 new"
    assert_not_includes response.body, "Customer is currently in the chat room"

    # Unread queue filters down to unread conversations only
    get conversations_url, params: { queue: "unread" }
    assert_response :success
    assert_includes response.body, @conv.chat_number
    assert_not_includes response.body, read_conv.chat_number

    # Show page shows Offline when customer is offline and highlights unseen message
    get conversation_url(@conv)
    assert_response :success
    assert_includes response.body, 'id="conversation_presence_badge"'
    assert_includes response.body, 'data-presence-state="offline"'
    assert_includes response.body, "Offline"
    assert_includes response.body, "New messages (1)"
    assert_includes response.body, "1 unread"
    assert_includes response.body, "markReadNow"
    assert_includes response.body, 'data-unread-message="true"'

    # Customer enters @conv -> LIVE on @conv, Online · Away on read_conv (same contact)
    Conversations::PresenceTracker.touch(@conv, "tab-1")
    get conversations_url
    assert_response :success
    assert_includes response.body, 'data-presence="live"'
    assert_includes response.body, 'data-presence="online"'
    assert_includes response.body, "Customer is currently in the chat room"
    assert_includes response.body, "Customer is online in another chat or page"

    get conversation_url(@conv)
    assert_response :success
    assert_includes response.body, 'data-presence-state="live"'
    assert_includes response.body, "LIVE"

    get conversation_url(read_conv)
    assert_response :success
    assert_includes response.body, 'data-presence-state="online"'
    assert_includes response.body, "Online · Away"

    # Customer disconnects -> Offline with Last seen on both
    Conversations::PresenceTracker.leave(@conv, "tab-1")
    get conversation_url(@conv)
    assert_response :success
    assert_includes response.body, 'data-presence-state="offline"'
    assert_includes response.body, "Last seen"

    # Agent replies -> marks contact messages read
    post conversation_messages_url(@conv), params: { body: "On it right now!" }
    assert_redirected_to conversation_path(@conv)
    assert_equal 0, @conv.messages.unread_by_agent.count
  ensure
    Conversations::PresenceTracker.clear_all!
  end

  private

  def sign_in_agent(agent)
    post session_url, params: { email: agent.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(agent.otp_secret).now }
  end
end
