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
end
