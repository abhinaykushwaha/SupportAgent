require "test_helper"

class MessagesCreateServiceTest < ActiveSupport::TestCase
  setup do
    @app = App.create!(name: "Social App", slug: "social-app")
    @contact = Contact.create!(app: @app, external_user_id: "u1", locale: "en")
    @agent1 = Agent.create!(app: @app, email: "a1@example.com", name: "Agent 1", password: "secure_password_123", role: "agent")
    @agent2 = Agent.create!(app: @app, email: "a2@example.com", name: "Agent 2", password: "secure_password_123", role: "agent")
    @conv = Conversation.create!(app: @app, contact: @contact, status: "open", priority: "normal", channel: "widget")
  end

  test "deduplicates retries with the same client_message_id" do
    first = Messages::CreateService.new(
      conversation: @conv,
      sender: @contact,
      body: "Help please",
      client_message_id: "retry-1"
    ).call

    second = Messages::CreateService.new(
      conversation: @conv,
      sender: @contact,
      body: "Help please",
      client_message_id: "retry-1"
    ).call

    assert first[:created]
    assert_not second[:created]
    assert_equal first[:message].id, second[:message].id
    assert_equal 1, @conv.messages.count
  end

  test "persists messages from two agents in order" do
    r1 = Messages::CreateService.new(conversation: @conv, sender: @agent1, body: "First reply", client_message_id: "a1-1").call
    r2 = Messages::CreateService.new(conversation: @conv, sender: @agent2, body: "Second reply", client_message_id: "a2-1").call

    assert r1[:created]
    assert r2[:created]
    ordered = @conv.messages.order(id: :asc).pluck(:sender_id, :body)
    assert_equal [ [ @agent1.id, "First reply" ], [ @agent2.id, "Second reply" ] ], ordered
  end
end
