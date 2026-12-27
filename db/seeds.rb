# Fake development seed data only (never use real customer data in dev/test).
require_relative "seeds/help_articles"
require_relative "seeds/vindhyaspaces"
require_relative "seeds/promotional_campaigns"

if Rails.env.development?
  app = App.find_or_create_by!(slug: "example-social") do |a|
    a.name = "Example Social"
    a.branding = { "primary_color" => "#0f172a", "welcome_text" => "How can we help?" }
    a.allowed_domains = [ "http://localhost:3000", "https://example-social.com" ]
    a.ai_instructions = "Answer concisely using only published help articles."
    a.active = true
  end

  DRAFT_HELP_ARTICLES.each do |attrs|
    Article.find_or_create_by!(app: app, locale: "en", slug: attrs[:slug]) do |article|
      article.title = attrs[:title]
      article.body = attrs[:body]
      article.status = "draft"
    end
  end

  seed_promotional_campaigns!(app)

  puts "Seeded development app: #{app.name} (#{app.slug}) with #{app.articles.count} draft articles and #{app.promotional_campaigns.count} campaigns"
end
