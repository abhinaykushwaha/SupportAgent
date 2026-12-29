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

  test "renders configurable widget color palette and safe tab classes" do
    @support_app.update!(branding: {
      "primary_color" => "#312e81",
      "primary_text_color" => "#fefce8",
      "surface_color" => "#ffffff",
      "background_color" => "#f5f5fb",
      "border_color" => "#e0e0f0",
      "text_color" => "#1e1b4b",
      "muted_text_color" => "#5b5882"
    })

    get widget_url(app: @support_app.slug)
    assert_response :success
    assert_includes response.body, "data-widget-colors-value="
    assert_includes response.body, "#312e81"
    assert_includes response.body, "#fefce8"
    assert_includes response.body, "widget-tab-active"
    assert_includes response.body, "widget-tab-inactive"
    assert_not_includes response.body, "hover:text-[#111318]"

    # Welcome avatar adapts to theme instead of hardcoded dark #171b23
    Agent.create!(app: @support_app, email: "va@example.com", name: "Vindhya Agent", password: "secure_password_123", role: "agent")
    get widget_url(app: @support_app.slug)
    assert_response :success
    assert_includes response.body, "widget-avatar-agent"
    assert_not_includes response.body, "bg-[#171b23]"

    # Rejects invalid non-hex color
    @support_app.branding = { "primary_text_color" => "red;color:black" }
    assert_not @support_app.valid?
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
