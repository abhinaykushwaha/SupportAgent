require "test_helper"
require "tempfile"

class WidgetAttachmentsTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @contact1 = Contact.create!(app: @support_app, external_user_id: "u1", locale: "en", verified: true)
    @contact2 = Contact.create!(app: @support_app, external_user_id: "u2", locale: "en", verified: true)

    _, @token1 = WidgetSession.issue_for(app: @support_app, contact: @contact1)
    _, @token2 = WidgetSession.issue_for(app: @support_app, contact: @contact2)
  end

  test "uploads allowed file with UUID filename and enforces download permissions" do
    file = Tempfile.new([ "screenshot", ".txt" ])
    file.write("hello support")
    file.rewind
    uploaded = Rack::Test::UploadedFile.new(file.path, "text/plain")

    post "/api/v1/attachments",
         params: { file: uploaded, body: "See attached", client_message_id: "att-1" },
         headers: { "Authorization" => "Bearer #{@token1}" }

    assert_response :created
    attachment_info = response.parsed_body["attachment"]
    assert_match(/\A[0-9a-f\-]{36}\.txt\z/, attachment_info["filename"])
    assert_equal false, attachment_info["is_image"]
    assert_nil attachment_info["preview_url"]
    assert_equal 1, response.parsed_body.dig("message", "attachments")&.size

    # Owner can download (inline param ignored for non-images)
    get "#{attachment_info['download_url']}?inline=1", headers: { "Authorization" => "Bearer #{@token1}" }
    assert_response :redirect
    assert_includes response.location, "disposition=attachment"

    # Messages API includes attachment metadata
    get "/api/v1/messages", headers: { "Authorization" => "Bearer #{@token1}" }
    assert_response :success
    msg_attachments = response.parsed_body["messages"].last["attachments"]
    assert_equal 1, msg_attachments.size
    assert_equal attachment_info["id"], msg_attachments.first["id"]

    # Another contact cannot download
    get attachment_info["download_url"], headers: { "Authorization" => "Bearer #{@token2}" }
    assert_response :forbidden
  ensure
    file&.close
    file&.unlink
  end

  test "image attachment broadcasts with preview metadata and renders on agent inbox" do
    png_bytes = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/p9sAAAAASUVORK5CYII=")
    file = Tempfile.new([ "shot", ".png" ])
    file.binmode
    file.write(png_bytes)
    file.rewind
    uploaded = Rack::Test::UploadedFile.new(file.path, "image/png")

    post "/api/v1/attachments",
         params: { file: uploaded, client_message_id: "img-1" },
         headers: { "Authorization" => "Bearer #{@token1}" }

    assert_response :created
    att = response.parsed_body["attachment"]
    assert_equal true, att["is_image"]
    assert_match(%r{\A/rails/active_storage/}, att["preview_url"])

    # Image supports inline=1 preview
    get "#{att['download_url']}?inline=1", headers: { "Authorization" => "Bearer #{@token1}" }
    assert_response :redirect
    assert_includes response.location, "disposition=inline"

    # Agent inbox renders image preview and hides literal "[Attachment]"
    agent = Agent.create!(
      app: @support_app,
      email: "att-agent@example.com",
      name: "Attachment Agent",
      password: "super_secure_password_123",
      role: "agent"
    )
    agent.ensure_otp_secret!
    agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @support_app, agent: agent, role: "agent")
    post session_url, params: { email: agent.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(agent.otp_secret).now }

    conv = Conversation.find_by!(app_id: @support_app.id, contact_id: @contact1.id)
    get conversation_url(conv)
    assert_response :success
    assert_includes response.body, "#{att['download_url']}?inline=1"
    assert_includes response.body, "data-lightbox-src="
    assert_not_includes response.body, ">[Attachment]<"
  ensure
    file&.close
    file&.unlink
  end

  test "rejects disallowed HTML file upload" do
    file = Tempfile.new([ "evil", ".html" ])
    file.write("<script>alert(1)</script>")
    file.rewind
    uploaded = Rack::Test::UploadedFile.new(file.path, "text/html")

    post "/api/v1/attachments",
         params: { file: uploaded },
         headers: { "Authorization" => "Bearer #{@token1}" }

    assert_response :unprocessable_entity
  ensure
    file&.close
    file&.unlink
  end
end
