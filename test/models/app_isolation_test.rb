require "test_helper"

class AppIsolationTest < ActiveSupport::TestCase
  test "requires app_id on app-scoped models" do
    contact = Contact.new(name: "Fake User", locale: "en")
    assert_not contact.valid?
    assert_includes contact.errors[:app_id], "can't be blank"

    conversation = Conversation.new(status: "bot", priority: "normal", channel: "widget")
    assert_not conversation.valid?
    assert_includes conversation.errors[:app_id], "can't be blank"

    message = Message.new(sender_type: "contact", body: "Hello")
    assert_not message.valid?
    assert_includes message.errors[:app_id], "can't be blank"

    article = Article.new(title: "Help", slug: "help", locale: "en", body: "Body", status: "draft")
    assert_not article.valid?
    assert_includes article.errors[:app_id], "can't be blank"
  end

  test "normalizes agent email and validates role" do
    agent = Agent.new(
      email: "  Agent@Example.COM ",
      name: "Test Agent",
      password: "secure_password_123",
      role: "invalid"
    )
    assert_not agent.valid?
    assert_equal "agent@example.com", agent.email
    assert_includes agent.errors[:role], "is not included in the list"
  end

  test "enforces unique client_message_id per app and conversation" do
    app = App.create!(name: "App One", slug: "app-one")
    contact = Contact.create!(app: app, external_user_id: "u1", locale: "en")
    conv = Conversation.create!(app: app, contact: contact, status: "bot", priority: "normal", channel: "widget")

    Message.create!(app: app, conversation: conv, sender_type: "contact", body: "Hi", client_message_id: "msg-1")
    dup = Message.new(app: app, conversation: conv, sender_type: "contact", body: "Hi", client_message_id: "msg-1")

    assert_not dup.valid?
    assert_includes dup.errors[:client_message_id], "has already been taken"
  end

  test "formats conversation chat_number with app name prefix" do
    app = App.create!(name: "VindhyaSpaces", slug: "vindhya-test")
    contact = Contact.create!(app: app, external_user_id: "u-chat-num")
    conv = Conversation.create!(app: app, contact: contact, status: "bot", priority: "normal", channel: "widget")

    assert_equal "VIN", app.chat_prefix
    assert_equal format("VIN-%04d", conv.id), conv.chat_number
  end

  test "assigns unique random hex public_uid and auto-generates hex slug when blank" do
    app = App.create!(name: "Pulse Social")
    assert_match(/\Aapp_[0-9a-f]{12}\z/, app.public_uid)
    assert_equal app.public_uid, app.to_param
    assert_match(/\Apulse-social-[0-9a-f]{6}\z/, app.slug)
    assert_equal app, App.find_param!(app.public_uid)

    contact = Contact.create!(app: app, external_user_id: "u-uid")
    conv = Conversation.create!(app: app, contact: contact, status: "bot", priority: "normal", channel: "widget")
    assert_match(/\Aconv_[0-9a-f]{12}\z/, conv.public_uid)
    assert_equal conv, Conversation.find_param!(conv.public_uid)
  end
end
