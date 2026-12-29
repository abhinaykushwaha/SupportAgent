require "test_helper"

class PromotionalCampaignsTest < ActionDispatch::IntegrationTest
  setup do
    @app_a = App.create!(name: "PulseSocial", slug: "pulse-social", approval_status: "approved", active: true)
    @app_b = App.create!(name: "OtherSocial", slug: "other-social", approval_status: "approved", active: true)

    @platform_admin = PlatformAdmin.create!(
      email: "admin@supportdesk.local",
      name: "Owner",
      password: "super_secure_password_123"
    )
    @platform_admin.ensure_otp_secret!
    @platform_admin.update!(otp_required_for_login: true)

    @agent = Agent.create!(
      app: @app_a,
      email: "agent@pulse.local",
      name: "Pulse Agent",
      password: "super_secure_password_123",
      role: "admin"
    )
    @agent.ensure_otp_secret!
    @agent.update!(otp_required_for_login: true)
    AppMembership.create!(app: @app_a, agent: @agent, role: "admin")

    @global_camp = PromotionalCampaign.create!(
      name: "Global Winter",
      occasion_type: "christmas",
      theme_preset: "winter_frost",
      target_countries: [ "ALL" ],
      headline: "Winter Holiday Sale — 40% Off",
      discount_code: "WINTER40",
      cta_label: "Claim 40% Off",
      cta_url: "/register",
      starts_at: 1.hour.ago,
      ends_at: 5.days.from_now,
      active: true,
      priority: 50
    )

    @india_camp = PromotionalCampaign.create!(
      name: "India Diwali",
      occasion_type: "diwali",
      theme_preset: "diwali_gold",
      target_countries: [ "IN" ],
      headline: "Diwali Gold Sale — 50% Off",
      discount_code: "DIWALI50",
      cta_label: "Claim Diwali Offer",
      cta_url: "/register",
      starts_at: 1.hour.ago,
      ends_at: 5.days.from_now,
      active: true,
      priority: 100
    )

    @us_camp = PromotionalCampaign.create!(
      name: "US Black Friday",
      occasion_type: "black_friday",
      theme_preset: "black_friday_obsidian",
      target_countries: [ "US", "GB" ],
      headline: "Black Friday Deal — 60% Off",
      discount_code: "BFCM60",
      starts_at: 1.hour.ago,
      ends_at: 5.days.from_now,
      active: true,
      priority: 100
    )
  end

  test "renders platform campaigns only on SupportDesk home and never inside customer apps" do
    # India visitor on SupportDesk home sees higher-priority Diwali offer
    get root_url, headers: { "CF-IPCountry" => "IN" }
    assert_response :success
    assert_includes response.body, "DIWALI50"
    assert_includes response.body, "campaign-banner-diwali_gold"
    assert_includes response.body, "campaign-tilt-card"

    # US visitor sees Black Friday via X-Country-Code
    get root_url, headers: { "X-Country-Code" => "US" }
    assert_response :success
    assert_includes response.body, "BFCM60"
    assert_includes response.body, "campaign-banner-black_friday_obsidian"

    # Unmatched country (DE) or ignored Tor/unknown code (XX) falls back to ALL
    get root_url, headers: { "CF-IPCountry" => "DE" }
    assert_response :success
    assert_includes response.body, "WINTER40"

    get root_url, headers: { "CF-IPCountry" => "XX" }
    assert_response :success
    assert_includes response.body, "WINTER40"

    # Customer app surfaces (Help Center, Widget, Public Help Form) never render platform campaigns
    get help_center_url(app_slug: @app_a.slug), headers: { "CF-IPCountry" => "IN" }
    assert_response :success
    assert_not_includes response.body, "DIWALI50"
    assert_not_includes response.body, 'aria-label="Promotional announcement"'

    get widget_url(app: @app_a.slug), headers: { "CF-IPCountry" => "IN" }
    assert_response :success
    assert_not_includes response.body, "DIWALI50"

    get public_help_url(app_slug: @app_a.slug), headers: { "CF-IPCountry" => "US" }
    assert_response :success
    assert_not_includes response.body, "BFCM60"
  end

  test "non-platform-admin agents cannot access admin campaigns console and inbox stays clean" do
    sign_in_agent(@agent)

    get admin_campaigns_url
    assert_redirected_to root_path

    post admin_campaigns_url, params: { promotional_campaign: { name: "Hacked", headline: "No" } }
    assert_redirected_to root_path

    # Agent Inbox stays distraction-free (no campaign banner or atmosphere canvas)
    get conversations_url, headers: { "CF-IPCountry" => "IN" }
    assert_response :success
    assert_not_includes response.body, 'aria-label="Promotional announcement"'
    assert_not_includes response.body, 'data-controller="occasion-theme"'
  end

  test "platform admin can manage platform-wide campaigns without any app binding" do
    sign_in_platform_admin(@platform_admin)

    get admin_campaigns_url
    assert_response :success
    assert_includes response.body, "Campaigns &amp; Occasions"
    assert_includes response.body, "Global Winter"
    assert_not_includes response.body, "All Apps"
    assert_not_includes response.body, @app_a.name

    # Unsafe javascript: URL rejected
    post admin_campaigns_url, params: {
      promotional_campaign: {
        name: "Bad URL",
        occasion_type: "custom",
        theme_preset: "clean_minimal",
        target_countries: [ "ALL" ],
        headline: "Click me",
        cta_url: "javascript:alert(1)"
      }
    }
    assert_response :unprocessable_entity
    assert_nil PromotionalCampaign.find_by(name: "Bad URL")

    # Valid platform-wide creation (app_id always nil even if passed)
    post admin_campaigns_url, params: {
      promotional_campaign: {
        app_id: @app_a.id,
        name: "Eid Special",
        occasion_type: "eid",
        theme_preset: "diwali_gold",
        target_countries: [ "AE", "IN" ],
        headline: "Eid Mubarak — 25% Off",
        discount_code: "EID25",
        cta_label: "Explore",
        cta_url: "https://example.com/eid",
        priority: 40,
        active: "1",
        show_top_banner: "1",
        enable_marquee: "1",
        show_countdown: "1",
        enable_3d_atmosphere: "1"
      }
    }
    assert_redirected_to admin_campaigns_path
    created = PromotionalCampaign.find_by!(name: "Eid Special")
    assert_nil created.app_id
    assert_equal %w[AE IN], created.target_countries
    assert AuditLog.where(app_id: nil, actor_type: "PlatformAdmin", action: "admin.campaign_created", target_id: created.id).exists?

    # Turbo Stream pause & activate toggle
    patch toggle_active_admin_campaign_url(created), as: :turbo_stream
    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_not created.reload.active?
    assert_includes response.body, "Paused"
    assert AuditLog.where(app_id: nil, actor_type: "PlatformAdmin", action: "admin.campaign_paused", target_id: created.id).exists?

    patch toggle_active_admin_campaign_url(created), as: :turbo_stream
    assert_response :success
    assert created.reload.active?
    assert AuditLog.where(app_id: nil, actor_type: "PlatformAdmin", action: "admin.campaign_activated", target_id: created.id).exists?

    # Delete
    delete admin_campaign_url(created)
    assert_redirected_to admin_campaigns_path
    assert_nil PromotionalCampaign.find_by(id: created.id)
    assert AuditLog.where(app_id: nil, actor_type: "PlatformAdmin", action: "admin.campaign_deleted").exists?
  end

  private

  def sign_in_agent(agent)
    post session_url, params: { email: agent.email, password: "super_secure_password_123" }
    post two_factor_url, params: { code: ROTP::TOTP.new(agent.otp_secret).now }
  end

  def sign_in_platform_admin(admin)
    post admin_login_url, params: { email: admin.email, password: "super_secure_password_123" }
    post admin_two_factor_url, params: { code: ROTP::TOTP.new(admin.otp_secret).now }
  end
end
