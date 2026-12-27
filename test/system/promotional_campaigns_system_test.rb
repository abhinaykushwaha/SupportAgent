require "application_system_test_case"

class PromotionalCampaignsSystemTest < ApplicationSystemTestCase
  setup do
    @support_app = App.create!(name: "PulseSocial", slug: "pulse-social", approval_status: "approved", active: true)
    @platform_admin = PlatformAdmin.create!(
      email: "sysadmin@supportdesk.local",
      name: "System Owner",
      password: "super_secure_password_123"
    )
    @platform_admin.ensure_otp_secret!
    @platform_admin.update!(otp_required_for_login: true)

    @campaign = PromotionalCampaign.create!(
      app: @support_app,
      name: "Winter Holiday Sale",
      occasion_type: "christmas",
      theme_preset: "winter_frost",
      target_countries: [ "ALL" ],
      headline: "Winter Holiday Sale — Flat 40% Off Annual Plans",
      discount_code: "WINTER40",
      cta_label: "Claim Offer",
      cta_url: "/register",
      starts_at: 1.hour.ago,
      ends_at: 5.days.from_now,
      active: true,
      priority: 100
    )
  end

  test "visitor sees banner with copy/dismiss controls and admin pauses campaign" do
    visit help_center_path(app_slug: @support_app.slug)
    assert_text "Winter Holiday Sale — Flat 40% Off Annual Plans"
    assert_text "WINTER40"
    assert_selector 'button[data-action="click->campaign-banner#copyCode"]'
    assert_selector 'button[aria-label="Dismiss promotional banner"][data-action="click->campaign-banner#dismiss"]'
    assert_selector 'canvas[data-controller="occasion-theme"][data-occasion-theme-preset-value="winter_frost"]'

    visit admin_login_path
    fill_in "Admin Email", with: @platform_admin.email
    fill_in "Password", with: "super_secure_password_123"
    click_button "Continue to 2FA"

    fill_in "6-digit code", with: ROTP::TOTP.new(@platform_admin.otp_secret).now
    click_button "Verify & Enter Console"

    click_link "Campaigns"
    assert_text "Campaigns & Occasions"
    assert_text "Winter Holiday Sale"

    click_button "Pause"
    assert_text "Paused"
    assert_not @campaign.reload.active?

    visit help_center_path(app_slug: @support_app.slug)
    assert_no_selector '[aria-label="Promotional announcement"]'
  end
end
