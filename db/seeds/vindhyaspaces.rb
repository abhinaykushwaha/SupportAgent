# Development-only seed data for integrating vindhyaspaces-rails (http://localhost:3001)
if Rails.env.development?
  Plan.seed_defaults!

  platform_admin = PlatformAdmin.find_or_create_by!(email: "owner@supportdesk.local") do |pa|
    pa.name = "SupportDesk Owner"
    pa.password = "OwnerSuperSecret123!"
    pa.active = true
  end

  key_dir = Rails.root.join("tmp/dev_keys")
  FileUtils.mkdir_p(key_dir)

  widget_key_path = key_dir.join("vindhyaspaces_widget_es256_private.pem")
  widget_ec = if File.exist?(widget_key_path)
    OpenSSL::PKey::EC.new(File.read(widget_key_path))
  else
    ec = OpenSSL::PKey::EC.generate("prime256v1")
    File.write(widget_key_path, ec.to_pem)
    ec
  end

  data_api_ec = OpenSSL::PKey::EC.generate("prime256v1")

  vs_app = App.find_or_initialize_by(slug: "vindhyaspaces")
  vs_app.assign_attributes(
    name: "VindhyaSpaces",
    plan: vs_app.plan || Plan.find_by(slug: "growth"),
    branding: {
      "primary_color" => "#0f172a",
      "welcome_text" => "VindhyaSpaces Property & Seller Support"
    },
    allowed_domains: [ "http://localhost:3001", "http://127.0.0.1:3001" ],
    signing_public_key: widget_ec.public_to_pem,
    data_api_base_url: "http://localhost:3001/support/v1",
    data_api_private_key_pem: vs_app.data_api_private_key_pem.presence || data_api_ec.to_pem,
    data_api_public_key_pem: vs_app.data_api_public_key_pem.presence || data_api_ec.public_to_pem,
    ai_instructions: "Answer concisely using only published VindhyaSpaces help articles. Never promise refunds, plan changes, or property moderation overrides.",
    active: true
  )
  vs_app.save!

  admin = Agent.find_or_create_by!(email: "admin@vindhyaspaces.local") do |a|
    a.name = "VindhyaSpaces Admin"
    a.password = "VindhyaAdmin123!"
    a.role = "admin"
    a.active = true
  end
  AppMembership.find_or_create_by!(app: vs_app, agent: admin) { |m| m.role = "admin" }

  DataTool.find_or_create_by!(app: vs_app, name: "get_account_status") do |t|
    t.description = "Read buyer/seller account status and plan state"
    t.access_level = "user_verified"
    t.protocol = "rest_v1"
    t.allowed_fields = %w[status reason_code since]
    t.active = true
  end

  DataTool.find_or_create_by!(app: vs_app, name: "count_properties_by_city") do |t|
    t.description = "Get the live count of available properties in a city (e.g. Rewa, Satna, Sidhi, Singrauli)"
    t.access_level = "public_catalog"
    t.protocol = "rest_v1"
    t.input_schema = {
      "type" => "object",
      "properties" => {
        "city" => { "type" => "string", "description" => "City name such as Rewa, Satna, Sidhi, or Singrauli" }
      },
      "required" => [ "city" ]
    }
    t.allowed_fields = %w[city count available_for_rent available_for_sale]
    t.active = false # Admin activates once VindhyaSpaces exposes /support/v1/tools/count_properties_by_city
  end

  embedder = Knowledge::EmbedderService.new

  vs_articles = [
    {
      slug: "list-a-property",
      title: "How to list a property on VindhyaSpaces",
      body: "Sign in to your seller account, click Post Property, select your city and locality, upload clear photos, and submit for listing review."
    },
    {
      slug: "boost-property-listing",
      title: "How to boost your property visibility",
      body: "Open your Seller Dashboard, select the active property, and click Boost to feature it at the top of city search results."
    },
    {
      slug: "seller-plans-and-billing",
      title: "Seller subscription plans and payment verification",
      body: "View available plans under /plans. If a payment was deducted but your plan did not activate, contact human support with your order reference."
    },
    {
      slug: "building-3d-visualizer",
      title: "Using the 3D Building & Unit Visualizer",
      body: "Open Seller > Buildings to generate floors and units, toggle unit availability, and let buyers inspect available units in 3D."
    },
    {
      slug: "chat-with-sellers",
      title: "Messaging property sellers safely",
      body: "Click Start Chat on any property page to message the verified seller directly inside VindhyaSpaces. Never share OTPs or advance payments outside verified channels."
    },
    {
      slug: "browse-properties-by-city",
      title: "How to check available properties by city (Rewa, Satna, Sidhi, Singrauli)",
      body: "Open the Properties page and filter by City (such as Rewa, Satna, Sidhi, or Singrauli), locality, budget, or property type to see the live count and all currently available listings."
    }
  ]

  vs_articles.each do |attrs|
    article = Article.find_or_initialize_by(app: vs_app, locale: "en", slug: attrs[:slug])
    article.assign_attributes(
      author: admin,
      title: attrs[:title],
      body: attrs[:body],
      status: "published",
      published_at: article.published_at || Time.current
    )
    article.save!
    embedder.index_article!(article)
  end

  SavedReply.find_or_create_by!(app: vs_app, shortcut: "boost-help") do |sr|
    sr.title = "Property Boost Guide"
    sr.body = "You can boost any active listing from Dashboard > Properties > Boost. Let us know if you need help with your seller plan."
  end

  SavedReply.find_or_create_by!(app: vs_app, shortcut: "payment-check") do |sr|
    sr.title = "Payment Verification"
    sr.body = "Our billing team is checking your payment order status. We never ask for your card number, PIN, or OTP."
  end

  fake_seller = Contact.find_or_create_by!(app: vs_app, external_user_id: "vs_seller_101") do |c|
    c.name = "Fake Aarav Seller"
    c.email = "aarav.seller@example.com"
    c.verified = true
    c.locale = "en"
  end

  if vs_app.conversations.empty?
    conv = Conversation.create!(
      app: vs_app,
      contact: fake_seller,
      status: "open",
      priority: "high",
      channel: "widget",
      subject: "Seller plan payment pending",
      last_message_at: Time.current
    )
    Message.create!(
      app: vs_app,
      conversation: conv,
      sender_type: "contact",
      sender_id: fake_seller.id,
      body: "Hi, I subscribed to a seller plan on VindhyaSpaces but my building unit quota has not updated yet."
    )
  end

  puts "Seeded VindhyaSpaces (slug: #{vs_app.slug}) with #{vs_app.articles.published.count} published articles and #{vs_app.conversations.count} sample conversation(s)."
end
