require "test_helper"

class NotificationsAndReportsTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "PulseSocial", slug: "pulse-social", approval_status: "approved", active: true)
    @agent = Agent.create!(app: @support_app, email: "notif@pulse.local", name: "Notif Agent", password: "secure_password_123", role: "agent")
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: @agent, role: "agent")

    @contact = Contact.create!(app: @support_app, external_user_id: "u-notif", name: "Fake User", locale: "en")
    @conv = Conversation.create!(
      app: @support_app,
      contact: @contact,
      status: "resolved",
      priority: "high",
      channel: "widget",
      first_response_at: 10.seconds.ago,
      resolved_at: Time.current,
      last_message_at: Time.current
    )

    sign_in_agent(@agent)
  end

  test "agent can mark single notification read/unread, read all, and unread all" do
    n1 = AgentNotification.create!(app: @support_app, agent: @agent, conversation: @conv, kind: "handoff", title: "Urgent #1")
    n2 = AgentNotification.create!(app: @support_app, agent: @agent, conversation: @conv, kind: "new_message", title: "Reply #2")

    get notifications_url
    assert_response :success
    assert_includes response.body, "2 unread"

    patch toggle_read_notification_url(n1)
    assert n1.reload.read?
    assert_not n2.reload.read?

    patch toggle_read_notification_url(n1)
    assert_not n1.reload.read?

    post mark_all_read_notifications_url
    assert n1.reload.read?
    assert n2.reload.read?

    post mark_all_unread_notifications_url
    assert_not n1.reload.read?
    assert_not n2.reload.read?
  end

  test "reports renders dynamic cycle time dots from real conversations" do
    get reports_url
    assert_response :success
    assert_includes response.body, "1 data points"
    assert_includes response.body, @conv.chat_number
  end

  test "notifications index paginates results at 25 per page" do
    27.times do |i|
      AgentNotification.create!(app: @support_app, agent: @agent, conversation: @conv, kind: "handoff", title: "Alert #{i + 1}")
    end

    get notifications_url
    assert_response :success
    assert_includes response.body, "Page"
    assert_includes response.body, "27 total"

    get notifications_url(page: 2)
    assert_response :success
    assert_includes response.body, "Alert 1"
  end

  test "opening a notification automatically marks it read and redirects to conversation" do
    n1 = AgentNotification.create!(app: @support_app, agent: @agent, conversation: @conv, kind: "handoff", title: "Open me")
    n2 = AgentNotification.create!(app: @support_app, agent: @agent, conversation: @conv, kind: "new_message", title: "Keep unread")

    get notifications_url
    assert_response :success
    assert_includes response.body, open_notification_path(n1)
    assert_includes response.body, 'data-turbo-prefetch="false"'

    # Prefetch requests do not mark notification as read
    get open_notification_url(n1), headers: { "Sec-Purpose" => "prefetch" }
    assert_redirected_to conversation_path(@conv)
    assert_not n1.reload.read?

    # Normal click marks only the clicked notification as read
    get open_notification_url(n1)
    assert_redirected_to conversation_path(@conv)
    assert n1.reload.read?
    assert_not n2.reload.read?

    # Another agent cannot open this agent's notification
    other_agent = Agent.create!(app: @support_app, email: "other@pulse.local", name: "Other Agent", password: "secure_password_123", role: "agent")
    other_agent.ensure_otp_secret!
    other_agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: other_agent, role: "agent")
    delete session_url
    sign_in_agent(other_agent)

    get open_notification_url(n2)
    assert_response :not_found
    assert_not n2.reload.read?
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
