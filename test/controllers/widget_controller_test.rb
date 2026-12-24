require "test_helper"

class WidgetControllerTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(
      name: "Social <script>App</script>",
      slug: "social-app",
      allowed_domains: [ "https://example-social.com", "http://localhost:3000" ],
      active: true
    )
  end

  test "renders widget with per-app frame-ancestors CSP and escaped branding" do
    get widget_url(app: @support_app.slug)
    assert_response :success

    csp = response.headers["Content-Security-Policy"]
    assert_includes csp, "frame-ancestors 'self' https://example-social.com http://localhost:3000"
    assert_not_includes response.body, "<script>App</script>"
  end

  test "renders webview mode without close button" do
    get widget_url(app: @support_app.slug, webview: 1)
    assert_response :success
    assert_not_includes response.body, 'aria-label="Close"'
  end

  test "returns not found for unknown app" do
    get widget_url(app: "does-not-exist")
    assert_response :not_found
  end

  test "renders sample embed page" do
    get widget_sample_url(app: @support_app.slug)
    assert_response :success
    assert_includes response.body, "/widget.js"
  end
end
