require "application_system_test_case"

class AgentInboxSystemTest < ApplicationSystemTestCase
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @agent = Agent.create!(
      app: @support_app,
      email: "sysagent@example.com",
      name: "System Agent",
      password: "super_secure_password_123",
      role: "agent"
    )
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: @agent, role: "agent")

    @contact = Contact.create!(app: @support_app, external_user_id: "u99", name: "Fake Rohan", locale: "en")
    @conv = Conversation.create!(app: @support_app, contact: @contact, status: "open", priority: "normal", channel: "widget", last_message_at: Time.current)
    Message.create!(app: @support_app, conversation: @conv, sender_type: "contact", sender_id: @contact.id, body: "Need help with account")
  end

  test "agent logs in, searches, replies, adds note, assigns, and resolves" do
    visit new_session_path
    fill_in "Email", with: @agent.email
    fill_in "Password", with: "super_secure_password_123"
    click_button "Sign In"

    fill_in "6-digit code", with: ROTP::TOTP.new(@agent.otp_secret).now
    click_button "Verify"

    assert_text "Agent Inbox"
    fill_in "Search", with: "Rohan"
    click_button "Filter"
    click_link "##{@conv.id}"

    fill_in "Reply to user", with: "Hello Rohan, here is how to update your settings."
    click_button "Send Reply"
    assert_text "Hello Rohan, here is how to update your settings."

    fill_in "Add private note...", with: "Internal check complete."
    click_button "Add Note"
    assert_text "Internal check complete."

    select @agent.name, from: "Assignee"
    select "resolved", from: "Status"
    click_button "Update Conversation"
    assert_text "Status: resolved"
  end
end
