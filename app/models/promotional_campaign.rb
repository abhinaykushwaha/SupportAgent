class PromotionalCampaign < ApplicationRecord
  include PublicUid

  OCCASION_TYPES = %w[
    christmas
    winter
    new_year
    diwali
    holi
    eid
    black_friday
    flash_sale
    custom
  ].freeze

  THEME_PRESETS = %w[
    winter_frost
    diwali_gold
    new_year_midnight
    black_friday_obsidian
    holi_prism
    clean_minimal
  ].freeze

  COUNTRY_OPTIONS = [
    [ "All Countries (Global)", "ALL" ],
    [ "India (IN)", "IN" ],
    [ "United States (US)", "US" ],
    [ "United Kingdom (GB)", "GB" ],
    [ "Canada (CA)", "CA" ],
    [ "Australia (AU)", "AU" ],
    [ "Germany (DE)", "DE" ],
    [ "France (FR)", "FR" ],
    [ "Singapore (SG)", "SG" ],
    [ "United Arab Emirates (AE)", "AE" ]
  ].freeze

  HEX_COLOR_FORMAT = /\A#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})\z/
  ISO_COUNTRY_FORMAT = /\A(?:ALL|[A-Z]{2})\z/

  belongs_to :app

  has_public_uid prefix: "cmp"

  before_validation :normalize_fields

  validates :app_id, presence: true
  validates :name, presence: true, length: { maximum: 120 }
  validates :headline, presence: true, length: { maximum: 180 }
  validates :subtext, length: { maximum: 500 }, allow_blank: true
  validates :discount_code, length: { maximum: 40 }, format: { with: /\A[A-Z0-9_\-]+\z/, message: "only allows letters, numbers, dashes, and underscores" }, allow_blank: true
  validates :cta_label, length: { maximum: 50 }, allow_blank: true
  validates :occasion_type, presence: true, inclusion: { in: OCCASION_TYPES }
  validates :theme_preset, presence: true, inclusion: { in: THEME_PRESETS }
  validates :priority, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 1000 }
  validates :accent_color, format: { with: HEX_COLOR_FORMAT, message: "must be a valid hex color like #3B82F6" }, allow_blank: true
  validate :validate_cta_url
  validate :validate_target_countries
  validate :validate_schedule_window

  scope :for_app, ->(app_id) { where(app_id: app_id) }
  scope :enabled, -> { where(active: true) }
  scope :ordered_by_priority, -> { order(priority: :desc, starts_at: :desc, id: :desc) }
  scope :currently_live, ->(now = Time.current) {
    enabled
      .where("starts_at IS NULL OR starts_at <= ?", now)
      .where("ends_at IS NULL OR ends_at >= ?", now)
  }

  def self.theme_label(preset)
    {
      "winter_frost" => "Winter Frost (Ice, Snow & Evergreen)",
      "diwali_gold" => "Diwali Gold (Amber Embers & Rangoli)",
      "new_year_midnight" => "New Year Midnight (Champagne & Ink)",
      "black_friday_obsidian" => "Black Friday Obsidian (Metallic Sheen)",
      "holi_prism" => "Holi Prism (Architectural Spectrum)",
      "clean_minimal" => "Clean Minimal (Subtle Neutral)"
    }.fetch(preset.to_s, preset.to_s.humanize)
  end

  def self.occasion_label(occasion)
    {
      "christmas" => "Christmas",
      "winter" => "Winter Season",
      "new_year" => "New Year",
      "diwali" => "Diwali",
      "holi" => "Holi",
      "eid" => "Eid",
      "black_friday" => "Black Friday",
      "flash_sale" => "Flash Sale",
      "custom" => "Custom Occasion"
    }.fetch(occasion.to_s, occasion.to_s.humanize)
  end

  def live?(now = Time.current)
    return false unless active?
    return false if starts_at.present? && starts_at > now
    return false if ends_at.present? && ends_at < now

    true
  end

  def scheduled?(now = Time.current)
    active? && starts_at.present? && starts_at > now
  end

  def expired?(now = Time.current)
    ends_at.present? && ends_at < now
  end

  def paused?
    !active?
  end

  def display_status(now = Time.current)
    return "paused" if paused?
    return "expired" if expired?(now)
    return "scheduled" if scheduled?(now)

    "live"
  end

  def status_label(now = Time.current)
    case display_status(now)
    when "live" then "Live Now"
    when "scheduled" then "Scheduled"
    when "expired" then "Expired"
    else "Paused"
    end
  end

  def global?
    Array(target_countries).include?("ALL")
  end

  def matches_country?(country_code)
    normalized = country_code.to_s.strip.upcase
    targets = Array(target_countries).map(&:upcase)
    return true if targets.include?("ALL")
    return false if normalized.blank? || normalized == "ALL"

    targets.include?(normalized)
  end

  private

  def normalize_fields
    self.name = name.to_s.strip
    self.headline = headline.to_s.strip
    self.subtext = subtext.to_s.strip.presence
    self.discount_code = discount_code.to_s.strip.upcase.presence
    self.cta_label = cta_label.to_s.strip.presence
    self.cta_url = cta_url.to_s.strip.presence
    self.accent_color = accent_color.to_s.strip.presence
    self.priority = 0 if priority.nil?

    raw_countries = case target_countries
    when Array then target_countries
    when String then target_countries.split(/[\s,;]+/)
    else []
    end
    cleaned = raw_countries.map { |c| c.to_s.strip.upcase }.reject(&:blank?).uniq
    self.target_countries = cleaned.empty? ? [ "ALL" ] : cleaned
  end

  def validate_cta_url
    return if cta_url.blank?

    if cta_url.start_with?("/")
      if cta_url.start_with?("//") || cta_url.include?("\r") || cta_url.include?("\n")
        errors.add(:cta_url, "must be a safe relative path starting with a single /")
      end
      return
    end

    uri = URI.parse(cta_url)
    unless uri.scheme == "https" && uri.host.present? && !cta_url.include?("\r") && !cta_url.include?("\n")
      errors.add(:cta_url, "must be an https:// URL or a relative / path")
    end
  rescue URI::InvalidURIError
    errors.add(:cta_url, "is not a valid URL")
  end

  def validate_target_countries
    unless target_countries.is_a?(Array) && target_countries.any?
      errors.add(:target_countries, "must include at least one country code or ALL")
      return
    end

    invalid = target_countries.reject { |c| c.is_a?(String) && c.match?(ISO_COUNTRY_FORMAT) }
    errors.add(:target_countries, "contains invalid country code(s): #{invalid.join(', ')}") if invalid.any?
  end

  def validate_schedule_window
    return if starts_at.blank? || ends_at.blank?

    errors.add(:ends_at, "must be after start time") if ends_at <= starts_at
  end
end
