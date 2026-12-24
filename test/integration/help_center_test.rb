require "test_helper"

class HelpCenterTest < ActionDispatch::IntegrationTest
  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app", active: true)
    @published = Article.create!(
      app: @support_app,
      locale: "en",
      slug: "reset-password",
      title: "How to reset password",
      body: "Use the Forgot Password link.",
      status: "published",
      published_at: Time.current
    )
    Knowledge::EmbedderService.new(backend: "deterministic").index_article!(@published)

    @draft = Article.create!(
      app: @support_app,
      locale: "en",
      slug: "internal-draft",
      title: "Internal Draft",
      body: "Should not be public",
      status: "draft"
    )
  end

  test "public help center shows published articles and hides drafts" do
    get help_center_url(app_slug: @support_app.slug)
    assert_response :success
    assert_includes response.body, "How to reset password"
    assert_not_includes response.body, "Internal Draft"

    get help_article_url(app_slug: @support_app.slug, slug: @published.slug)
    assert_response :success
    assert_includes response.body, "Use the Forgot Password link."

    get help_article_url(app_slug: @support_app.slug, slug: @draft.slug)
    assert_response :not_found
  end
end
