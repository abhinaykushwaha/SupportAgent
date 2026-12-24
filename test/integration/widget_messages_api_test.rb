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
end
