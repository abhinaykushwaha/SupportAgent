require "test_helper"
require Rails.root.join("db/seeds/help_articles")

class KnowledgeSearchServiceTest < ActiveSupport::TestCase
  TEST_QUESTIONS = {
    "create-account" => "How do I sign up and create a new account?",
    "change-username" => "How can I change my username handle?",
    "reset-password" => "I forgot my password how do I reset it?",
    "enable-two-factor" => "How to scan QR code for two-factor authentication 2FA?",
    "backup-codes" => "Where do I use my single-use 2FA backup codes?",
    "hacked-account" => "Someone hacked my account and made unauthorized posts",
    "locked-account" => "Why is my account temporarily locked after unusual login?",
    "private-account" => "How do I make my posts private for approved followers?",
    "block-and-mute" => "How to block or mute another profile?",
    "mute-keywords" => "Hide posts containing specific muted words and hashtags",
    "report-harassment" => "How do I report harassment or abuse on a post?",
    "report-impersonation" => "Someone is pretending to be me impersonation account",
    "self-harm-support" => "Crisis support resources for self-harm Tele-MANAS 14416",
    "child-safety-policy" => "What is the child safety exploitation policy?",
    "posting-limits" => "What is the post character limit and how many images per post?",
    "edit-delete-posts" => "How do I permanently delete a post from my profile?",
    "bookmarks-and-lists" => "How to save bookmarks privately and organize Lists?",
    "direct-message-privacy" => "Control who can send Direct Messages DM permissions",
    "push-notifications" => "Customize mobile push notifications for mentions and likes",
    "email-notifications" => "How to unsubscribe from email summary digests?",
    "verification-badge" => "How do I become eligible for a verified badge?",
    "appeal-suspension" => "How can I appeal an account suspension mistake?",
    "billing-subscriptions" => "Where do I cancel renewal or view paid subscription invoices?",
    "refund-policy" => "How are subscription refund requests reviewed by billing?",
    "data-export" => "Download an archive copy of my posts and data",
    "delete-account" => "How to permanently deactivate and delete my account?",
    "third-party-apps" => "How do I revoke connected third-party OAuth apps?",
    "dark-mode-display" => "Switch display theme between Light and Dark mode",
    "language-settings" => "Change display language to Hindi or Gujarati",
    "sensitive-media-filter" => "Toggle hide sensitive media content filter"
  }.freeze

  setup do
    @support_app = App.create!(name: "Social App", slug: "social-app")
    @other_app = App.create!(name: "Other App", slug: "other-app")
    @embedder = Knowledge::EmbedderService.new(backend: "deterministic")
    @search = Knowledge::SearchService.new(embedder: @embedder)

    DRAFT_HELP_ARTICLES.each do |attrs|
      article = Article.create!(
        app: @support_app,
        locale: "en",
        slug: attrs[:slug],
        title: attrs[:title],
        body: attrs[:body],
        status: "published",
        published_at: Time.current
      )
      @embedder.index_article!(article)
    end
  end

  test "returns the right article for all 30 test questions" do
    assert_equal 30, TEST_QUESTIONS.size

    TEST_QUESTIONS.each do |expected_slug, question|
      results = @search.call(app_id: @support_app.id, query: question, limit: 3)
      returned_slugs = results.map { |r| r[:article].slug }
      assert_includes returned_slugs, expected_slug, "Expected '#{expected_slug}' for question: #{question}, got: #{returned_slugs}"
    end
  end

  test "never leaks articles across app_id or returns draft articles" do
    draft = Article.create!(
      app: @support_app,
      locale: "en",
      slug: "secret-draft",
      title: "Secret Draft Xylophone",
      body: "Xylophone internal draft only",
      status: "draft"
    )
    assert_equal 0, draft.chunks.count

    other_results = @search.call(app_id: @other_app.id, query: "reset password")
    assert_empty other_results
  end
end
