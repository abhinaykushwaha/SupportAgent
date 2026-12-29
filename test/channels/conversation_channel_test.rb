require "test_helper"

class ConversationChannelTest < ActionCable::Channel::TestCase
  setup do
    @app1 = App.create!(name: "App 1", slug: "app-1")
    @app2 = App.create!(name: "App 2", slug: "app-2")

    @contact1 = Contact.create!(app: @app1, external_user_id: "u1", locale: "en")
    @contact2 = Contact.create!(app: @app2, external_user_id: "u2", locale: "en")

    @agent1 = Agent.create!(app: @app1, email: "agent1@example.com", name: "Agent 1", password: "secure_password_123", role: "agent")
    AppMembership.create!(app: @app1, agent: @agent1, role: "agent")

    @conv1 = Conversation.create!(app: @app1, contact: @contact1, status: "open", priority: "normal", channel: "widget")
    @conv2 = Conversation.create!(app: @app2, contact: @contact2, status: "open", priority: "normal", channel: "widget")
  end

  test "contact can subscribe to own conversation and catch up after disconnect" do
    m1 = Message.create!(app: @app1, conversation: @conv1, sender_type: "contact", sender_id: @contact1.id, body: "One")
    m2 = Message.create!(app: @app1, conversation: @conv1, sender_type: "agent", sender_id: @agent1.id, body: "Two")

    stub_connection current_contact: @contact1, current_app: @app1, current_agent: nil
    subscribe conversation_id: @conv1.id

    assert subscription.confirmed?

    perform :catch_up, after_id: m1.id
    assert_equal 1, transmissions.last["messages"].size
    assert_equal m2.id, transmissions.last["messages"].first["id"]
  end

  test "contact cannot subscribe to another app conversation" do
    stub_connection current_contact: @contact1, current_app: @app1, current_agent: nil
    subscribe conversation_id: @conv2.id

    assert subscription.rejected?
  end

  test "agent cannot subscribe to unauthorized app conversation" do
    stub_connection current_agent: @agent1, current_contact: nil, current_app: nil
    subscribe conversation_id: @conv2.id

    assert subscription.rejected?
  end

  test "broadcasts typing indicator for agent and bot responder job" do
    stub_connection current_agent: @agent1, current_contact: nil, current_app: nil
    subscribe conversation_id: @conv1.id
    assert subscription.confirmed?

    assert_broadcast_on(@conv1, {
      type: "typing",
      sender_type: "agent",
      sender_id: @agent1.id,
      typing: true
    }) do
      perform :typing, typing: true
    end

    bot_conv = Conversation.create!(app: @app1, contact: @contact1, status: "bot", priority: "normal", channel: "widget")
    assert_broadcasts(bot_conv, 2) do
      Ai::BotResponderJob.perform_now(bot_conv.id)
    end
  end

  test "tracks customer 3-state presence across subscribe, multi-tab, another chat, and unsubscribe" do
    Conversations::PresenceTracker.clear_all!
    other_conv = Conversation.create!(app: @app1, contact: @contact1, status: "open", priority: "normal", channel: "widget")

    # Agent checks presence when customer is offline
    stub_connection current_agent: @agent1, current_contact: nil, current_app: nil
    subscribe conversation_id: @conv1.id
    assert subscription.confirmed?
    assert_equal "offline", transmissions.last["state"]
    assert_equal false, transmissions.last["online"]
    assert_equal false, transmissions.last["contact_online"]
    unsubscribe

    # Customer connects to @conv1 -> state is "live" on @conv1, "online" on other_conv
    stub_connection current_contact: @contact1, current_app: @app1, current_agent: nil
    subscribe conversation_id: @conv1.id
    assert subscription.confirmed?
    assert_equal "live", Conversations::PresenceTracker.state_for(@conv1)[:state]
    assert_equal "online", Conversations::PresenceTracker.state_for(other_conv)[:state]
    assert_not_nil Conversations::PresenceTracker.state_for(other_conv)[:last_seen_at]

    # Simulate second tab token keeping presence alive
    Conversations::PresenceTracker.touch(@conv1, "second-tab")
    assert_no_broadcasts(@conv1) do
      unsubscribe
    end
    assert_equal "live", Conversations::PresenceTracker.state_for(@conv1)[:state]

    # When last tab leaves -> goes offline with last_seen_at preserved
    assert Conversations::PresenceTracker.leave(@conv1, "second-tab")
    state_after = Conversations::PresenceTracker.state_for(@conv1)
    assert_equal "offline", state_after[:state]
    assert_equal false, state_after[:online]
    assert_equal false, state_after[:contact_online]
    assert_not_nil state_after[:last_seen_at]
  ensure
    Conversations::PresenceTracker.clear_all!
  end

  test "agent mark_read updates contact messages and notifications" do
    msg = Message.create!(app: @app1, conversation: @conv1, sender_type: "contact", sender_id: @contact1.id, body: "Need help")
    notif = AgentNotification.create!(app: @app1, agent: @agent1, conversation: @conv1, kind: "new_message", title: "New message")

    stub_connection current_agent: @agent1, current_contact: nil, current_app: nil
    subscribe conversation_id: @conv1.id
    assert subscription.confirmed?

    perform :mark_read, last_read_id: msg.id
    assert_not_nil msg.reload.read_at
    assert_not_nil notif.reload.read_at
  end
end
