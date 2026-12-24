# Fake development seed data only (never use real customer data in dev/test).
if Rails.env.development?
  app = App.find_or_create_by!(slug: "example-social") do |a|
    a.name = "Example Social"
    a.branding = { "primary_color" => "#0f172a", "welcome_text" => "How can we help?" }
    a.allowed_domains = [ "http://localhost:3000", "https://example-social.com" ]
    a.ai_instructions = "Answer concisely using only published help articles."
    a.active = true
  end

  puts "Seeded development app: #{app.name} (#{app.slug})"
end
