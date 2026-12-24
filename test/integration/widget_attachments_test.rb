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

    # Owner can download
    get attachment_info["download_url"], headers: { "Authorization" => "Bearer #{@token1}" }
    assert_response :redirect

    # Another contact cannot download
    get attachment_info["download_url"], headers: { "Authorization" => "Bearer #{@token2}" }
    assert_response :forbidden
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
