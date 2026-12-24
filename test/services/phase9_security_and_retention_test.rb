require "test_helper"

class Phase9SecurityAndRetentionTest < ActiveSupport::TestCase
  setup do
    @app1 = App.create!(name: "App 1", slug: "app-1")
    @app2 = App.create!(name: "App 2", slug: "app-2")

    @c1 = Contact.create!(app: @app1, external_user_id: "u1", email: "u1@example.com", locale: "en")
    @c2 = Contact.create!(app: @app2, external_user_id: "u2", email: "u2@example.com", locale: "en")
  end

  test "Privacy::DeleteContactService deletes only target app contact data" do
    conv1 = Conversation.create!(app: @app1, contact: @c1, status: "open", priority: "normal", channel: "widget")
    Message.create!(app: @app1, conversation: conv1, sender_type: "contact", sender_id: @c1.id, body: "Delete me")
    WidgetSession.issue_for(app: @app1, contact: @c1)

    conv2 = Conversation.create!(app: @app2, contact: @c2, status: "open", priority: "normal", channel: "widget")
    Message.create!(app: @app2, conversation: conv2, sender_type: "contact", sender_id: @c2.id, body: "Keep me")

    Privacy::DeleteContactService.new.call(app_id: @app1.id, contact_id: @c1.id)

    assert_nil Contact.find_by(id: @c1.id)
    assert_nil Conversation.find_by(id: conv1.id)
    assert_not_nil Contact.find_by(id: @c2.id)
    assert_not_nil Conversation.find_by(id: conv2.id)
  end

  test "Retention::PurgeJob purges old resolved conversations and keeps recent ones" do
    old_resolved = Conversation.create!(
      app: @app1, contact: @c1, status: "resolved", priority: "normal", channel: "widget",
      resolved_at: 13.months.ago
    )
    recent_resolved = Conversation.create!(
      app: @app1, contact: @c1, status: "resolved", priority: "normal", channel: "widget",
      resolved_at: 2.months.ago
    )
    open_conv = Conversation.create!(
      app: @app1, contact: @c1, status: "open", priority: "normal", channel: "widget"
    )

    purged = Retention::PurgeJob.perform_now(retention_months: 12)
    assert_equal 1, purged
    assert_nil Conversation.find_by(id: old_resolved.id)
    assert_not_nil Conversation.find_by(id: recent_resolved.id)
    assert_not_nil Conversation.find_by(id: open_conv.id)
  end

  test "AI_ENABLED=false off switch forces immediate human handoff" do
    old_val = ENV["AI_ENABLED"]
    ENV["AI_ENABLED"] = "false"

    conv = Conversation.create!(app: @app1, contact: @c1, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @app1, conversation: conv, sender_type: "contact", sender_id: @c1.id, body: "How do I post?")

    outcome = Ai::ReplyService.new.call(conv)
    assert_equal :handed_off, outcome
    assert conv.reload.bot_muted?
    assert_equal "open", conv.status
  ensure
    ENV["AI_ENABLED"] = old_val
  end
end
