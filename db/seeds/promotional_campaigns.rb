def seed_promotional_campaigns!(_app = nil)
  now = Time.current

  campaigns = [
    {
      name: "Christmas & Winter Mega Sale",
      occasion_type: "christmas",
      theme_preset: "winter_frost",
      target_countries: [ "ALL" ],
      headline: "Winter Holiday Sale — Flat 40% Off Annual Plans",
      subtext: "Launch AI-first customer support and multilingual help centers before the new year rush.",
      discount_code: "WINTER40",
      cta_label: "Claim 40% Off →",
      cta_url: "/register",
      starts_at: 1.day.ago.change(min: 0),
      ends_at: 5.days.from_now.change(min: 0),
      active: true,
      priority: 100,
      show_top_banner: true,
      enable_marquee: true,
      show_countdown: true,
      enable_3d_atmosphere: true,
      accent_color: "#38BDF8"
    },
    {
      name: "New Year 2027 Kickoff Offer",
      occasion_type: "new_year",
      theme_preset: "new_year_midnight",
      target_countries: [ "ALL" ],
      headline: "New Year 2027 Kickoff — Save 27% on Growth & Scale",
      subtext: "Start 2027 with automated safety triage, real-time inbox, and read-only MCP data tools.",
      discount_code: "NEWYEAR27",
      cta_label: "Explore Plans →",
      cta_url: "/#plans",
      starts_at: (now + 6.days).beginning_of_hour,
      ends_at: (now + 20.days).beginning_of_hour,
      active: true,
      priority: 80,
      show_top_banner: true,
      enable_marquee: true,
      show_countdown: true,
      enable_3d_atmosphere: true,
      accent_color: "#F5D07F"
    },
    {
      name: "Diwali Festival of Lights Sale",
      occasion_type: "diwali",
      theme_preset: "diwali_gold",
      target_countries: [ "IN" ],
      headline: "Diwali Festival of Lights — Flat 50% Off for India Teams",
      subtext: "Celebrate with Hindi, Gujarati, Hinglish, and English AI support built for fast-growing Indian apps.",
      discount_code: "DIWALI50",
      cta_label: "Claim Diwali Offer →",
      cta_url: "/register",
      starts_at: (now - 1.hour).beginning_of_hour,
      ends_at: (now + 10.days).beginning_of_hour,
      active: true,
      priority: 95,
      show_top_banner: true,
      enable_marquee: true,
      show_countdown: true,
      enable_3d_atmosphere: true,
      accent_color: "#FBBF24"
    },
    {
      name: "Black Friday Flash Deal",
      occasion_type: "black_friday",
      theme_preset: "black_friday_obsidian",
      target_countries: [ "US", "GB", "CA" ],
      headline: "Black Friday Flash Deal — 60% Off Your First 3 Months",
      subtext: "Exclusive limited-window offer for teams across the US, UK, and Canada.",
      discount_code: "BFCM60",
      cta_label: "Lock In 60% Off →",
      cta_url: "/register",
      starts_at: (now - 1.hour).beginning_of_hour,
      ends_at: (now + 4.days).beginning_of_hour,
      active: true,
      priority: 90,
      show_top_banner: true,
      enable_marquee: true,
      show_countdown: true,
      enable_3d_atmosphere: true,
      accent_color: "#F4F4F5"
    },
    {
      name: "Holi Color Splash Offer",
      occasion_type: "holi",
      theme_preset: "holi_prism",
      target_countries: [ "IN" ],
      headline: "Holi Color Splash — 30% Off Annual Workspaces",
      subtext: "Brighten your support experience with custom branding, saved replies, and instant handoff.",
      discount_code: "HOLI30",
      cta_label: "View Offer →",
      cta_url: "/#plans",
      starts_at: (now + 60.days).beginning_of_hour,
      ends_at: (now + 70.days).beginning_of_hour,
      active: true,
      priority: 75,
      show_top_banner: true,
      enable_marquee: false,
      show_countdown: true,
      enable_3d_atmosphere: true,
      accent_color: "#F472B6"
    }
  ]

  campaigns.each do |attrs|
    PromotionalCampaign.find_or_create_by!(app_id: nil, name: attrs[:name]) do |campaign|
      campaign.assign_attributes(attrs.merge(app_id: nil))
    end
  end
end
