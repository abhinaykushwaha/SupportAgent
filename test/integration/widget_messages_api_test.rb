require "test_helper"

class WidgetMessagesApiTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @contact = Contact.create!(app: @support_app, external_user_id: "u1", locale: "en", verified: true)
    _, @raw_token = WidgetSession.issue_for(app: @support_app, contact: @contact)
  end

  test "creates message idempotently and supports catch-up" do
    headers = { "Authorization" => "Bearer #{@raw_token}" }

    post "/api/v1/messages", params: { body: "Hello", client_message_id: "c1" }, headers: headers, as: :json
    assert_response :created
    first_id = response.parsed_body.dig("message", "id")

    # Retry with same client_message_id
    post "/api/v1/messages", params: { body: "Hello", client_message_id: "c1" }, headers: headers, as: :json
    assert_response :ok
    assert response.parsed_body["deduplicated"]
    assert_equal first_id, response.parsed_body.dig("message", "id")

    # Second message
    post "/api/v1/messages", params: { body: "Second", client_message_id: "c2" }, headers: headers, as: :json
    assert_response :created

    # Reconnect catch-up after first_id
    get "/api/v1/messages", params: { after_id: first_id }, headers: headers, as: :json
    assert_response :success
    assert_equal 1, response.parsed_body["messages"].size
    assert_equal "Second", response.parsed_body["messages"].first["body"]
  end

  test "lists previous conversations, starts a new chat, and blocks replies to closed chat" do
    headers = { "Authorization" => "Bearer #{@raw_token}" }

    c1 = Conversation.create!(app: @support_app, contact: @contact, status: "open", priority: "normal", channel: "widget", subject: "First chat")
    c2 = Conversation.create!(app: @support_app, contact: @contact, status: "resolved", priority: "normal", channel: "widget", subject: "Closed chat", resolved_at: Time.current)

    get "/api/v1/conversations", headers: headers, as: :json
    assert_response :success
    ids = response.parsed_body["conversations"].map { |c| c["id"] }
    assert_includes ids, c1.id
    assert_includes ids, c2.id

    # Continue open chat c1
    post "/api/v1/messages", params: { conversation_id: c1.id, body: "Still open", client_message_id: "open-1" }, headers: headers, as: :json
    assert_response :created

    # Closed chat c2 rejects new messages
    post "/api/v1/messages", params: { conversation_id: c2.id, body: "Try closed", client_message_id: "closed-1" }, headers: headers, as: :json
    assert_response :unprocessable_entity

    # Start a new chat
    post "/api/v1/conversations", params: { subject: "New topic" }, headers: headers, as: :json
    assert_response :created
    new_id = response.parsed_body.dig("conversation", "id")
    assert_not_equal c1.id, new_id
    assert_not_equal c2.id, new_id
  end

  test "widget articles API is app_id scoped and excludes drafts, and widget UI renders tabs" do
    @support_app.update!(approval_status: "approved", active: true)
    other_app = App.create!(name: "Other App", slug: "other-app", approval_status: "approved", active: true)

    pub = Article.create!(app: @support_app, locale: "en", slug: "reset-2fa", title: "Reset your 2FA", body: "Steps to reset 2FA safely.", status: "published")
    Article.create!(app: @support_app, locale: "en", slug: "secret-draft", title: "Secret Draft", body: "Internal draft.", status: "draft")
    Article.create!(app: other_app, locale: "en", slug: "other-guide", title: "Other App Guide", body: "Belongs to other app.", status: "published")

    get "/api/v1/articles", params: { app: @support_app.slug }, as: :json
    assert_response :success
    slugs = response.parsed_body["articles"].map { |a| a["slug"] }
    assert_includes slugs, pub.slug
    assert_not_includes slugs, "secret-draft"
    assert_not_includes slugs, "other-guide"

    get "/api/v1/articles", params: { app: @support_app.slug, q: "2FA" }, as: :json
    assert_response :success
    assert_equal [ pub.slug ], response.parsed_body["articles"].map { |a| a["slug"] }

    get widget_url(app: @support_app.slug)
    assert_response :success
    assert_includes response.body, "Messages"
    assert_includes response.body, "Articles"
    assert_includes response.body, "Search"
    assert_includes response.body, "Quick Actions"
    assert_includes response.body, "Expand view"
    assert_includes response.body, "Powered by"
    assert_includes response.body, "SupportDesk"
    assert_includes response.body, "Reset your 2FA"
  end
end
