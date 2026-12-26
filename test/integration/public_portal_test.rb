require "test_helper"

class PublicPortalTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "PulseSocial", slug: "pulse-social", approval_status: "approved", active: true)
    @article = Article.create!(
      app: @support_app,
      title: "Recover a Hacked Account",
      slug: "recover-hacked-account",
      locale: "en",
      status: "published",
      body: "## Immediate Steps\nChange your password and revoke unknown sessions."
    )
  end

  test "help center index, category filter, article reader, and status page render" do
    get help_center_url(app_slug: @support_app.slug)
    assert_response :success
    assert_includes response.body, "Browse by Topic"
    assert_includes response.body, "Recover a Hacked Account"

    get help_center_url(app_slug: @support_app.slug, category: "security")
    assert_response :success
    assert_includes response.body, "Hacked &amp; Security Guides"

    get help_article_url(app_slug: @support_app.slug, slug: @article.slug, locale: "en")
    assert_response :success
    assert_includes response.body, "On this page"
    assert_includes response.body, "Immediate Steps"

    get app_status_url(app_slug: @support_app.slug)
    assert_response :success
    assert_includes response.body, "All Systems Operational"
    assert_includes response.body, "14416"
  end

  test "public help form renders custom ui kit and submits request with ticket reference" do
    get public_help_url(app_slug: @support_app.slug)
    assert_response :success
    assert_includes response.body, 'data-controller="select"'
    assert_includes response.body, 'data-controller="dropzone"'

    assert_difference -> { Conversation.count }, 1 do
      post public_help_url(app_slug: @support_app.slug), params: {
        name: "Fake User",
        email: "fake@example.com",
        issue_type: "hacked_account",
        platform: "ios",
        subject: "Someone changed my password",
        body: "Please help me recover my account."
      }
    end

    assert_redirected_to public_help_path(app_slug: @support_app.slug)
    follow_redirect!
    assert_response :success
    assert_includes response.body, "Ticket Reference:"
  end
end
