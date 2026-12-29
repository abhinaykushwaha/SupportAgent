require "test_helper"
require_relative "../../db/seeds/promotional_campaigns"

class PromotionalCampaignTest < ActiveSupport::TestCase
  setup do
    @app = App.create!(name: "SeedApp", slug: "seed-app", approval_status: "approved", active: true)
  end

  test "validates safe cta_url and rejects unsafe schemes" do
    valid_urls = [ nil, "", "/register", "/#plans", "/help/seed-app", "https://example.com/sale" ]
    valid_urls.each do |url|
      campaign = build_campaign(cta_url: url)
      assert campaign.valid?, "Expected #{url.inspect} to be valid: #{campaign.errors.full_messages.to_sentence}"
    end

    unsafe_urls = [
      "javascript:alert(1)",
      "JAVASCRIPT:alert(1)",
      "data:text/html,<script>alert(1)</script>",
      "http://insecure.example.com",
      "//evil.example.com/phish",
      "vbscript:msgbox(1)"
    ]
    unsafe_urls.each do |url|
      campaign = build_campaign(cta_url: url)
      assert_not campaign.valid?, "Expected #{url.inspect} to be rejected"
      assert campaign.errors[:cta_url].any?, "Expected cta_url error for #{url.inspect}"
    end
  end

  test "validates country codes, accent color, and schedule window" do
    campaign = build_campaign(target_countries: [ "in", " us ", "in" ], accent_color: "#38BDF8")
    assert campaign.valid?
    assert_equal %w[IN US], campaign.target_countries
    assert campaign.matches_country?("IN")
    assert campaign.matches_country?("us")
    assert_not campaign.matches_country?("GB")

    bad_country = build_campaign(target_countries: [ "INDIA" ])
    assert_not bad_country.valid?
    assert bad_country.errors[:target_countries].any?

    bad_color = build_campaign(accent_color: "red")
    assert_not bad_color.valid?
    assert bad_color.errors[:accent_color].any?

    bad_dates = build_campaign(starts_at: 2.days.from_now, ends_at: 1.day.from_now)
    assert_not bad_dates.valid?
    assert bad_dates.errors[:ends_at].any?
  end

  test "reports live, scheduled, expired, and paused statuses accurately" do
    live = build_campaign(active: true, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
    assert live.live?
    assert_equal "Live Now", live.status_label

    scheduled = build_campaign(active: true, starts_at: 2.days.from_now, ends_at: 5.days.from_now)
    assert scheduled.scheduled?
    assert_equal "Scheduled", scheduled.status_label

    expired = build_campaign(active: true, starts_at: 5.days.ago, ends_at: 1.day.ago)
    assert expired.expired?
    assert_equal "Expired", expired.status_label

    paused = build_campaign(active: false, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
    assert paused.paused?
    assert_equal "Paused", paused.status_label
  end

  test "seed_promotional_campaigns! is idempotent and seeds all 5 platform occasions" do
    seed_promotional_campaigns!
    assert_equal 5, PromotionalCampaign.where(app_id: nil).count

    # Running a second time creates zero duplicates
    seed_promotional_campaigns!
    assert_equal 5, PromotionalCampaign.where(app_id: nil).count

    names = PromotionalCampaign.where(app_id: nil).pluck(:name)
    assert_includes names, "Christmas & Winter Mega Sale"
    assert_includes names, "New Year 2027 Kickoff Offer"
    assert_includes names, "Diwali Festival of Lights Sale"
    assert_includes names, "Black Friday Flash Deal"
    assert_includes names, "Holi Color Splash Offer"
  end

  private

  def build_campaign(overrides = {})
    PromotionalCampaign.new({
      name: "Winter Sale",
      occasion_type: "winter",
      theme_preset: "winter_frost",
      target_countries: [ "ALL" ],
      headline: "Save 40%",
      discount_code: "WINTER40",
      cta_label: "Claim Offer",
      cta_url: "/register",
      starts_at: 1.hour.ago,
      ends_at: 2.days.from_now,
      active: true,
      priority: 10
    }.merge(overrides))
  end
end
