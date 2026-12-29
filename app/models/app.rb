class App < ApplicationRecord
  include PublicUid

  APPROVAL_STATUSES = %w[pending approved rejected].freeze
  DEFAULT_WIDGET_COLOR = "#0f172a".freeze
  DEFAULT_WIDGET_COLORS = {
    "primary_color" => "#0f172a",
    "primary_text_color" => "#ffffff",
    "surface_color" => "#ffffff",
    "background_color" => "#f8fafc",
    "border_color" => "#e2e8f0",
    "text_color" => "#0f172a",
    "muted_text_color" => "#475569"
  }.freeze
  WIDGET_THEME_PRESETS = {
    "slate" => {
      label: "Crisp Slate",
      colors: DEFAULT_WIDGET_COLORS
    },
    "indigo" => {
      label: "Indigo Brand",
      colors: {
        "primary_color" => "#312e81",
        "primary_text_color" => "#ffffff",
        "surface_color" => "#ffffff",
        "background_color" => "#f5f5fb",
        "border_color" => "#e0e0f0",
        "text_color" => "#1e1b4b",
        "muted_text_color" => "#5b5882"
      }
    },
    "emerald" => {
      label: "Fresh Emerald",
      colors: {
        "primary_color" => "#047857",
        "primary_text_color" => "#ffffff",
        "surface_color" => "#ffffff",
        "background_color" => "#f2faf7",
        "border_color" => "#d1fae5",
        "text_color" => "#064e3b",
        "muted_text_color" => "#4b6b61"
      }
    },
    "obsidian" => {
      label: "Obsidian Dark",
      colors: {
        "primary_color" => "#3b82f6",
        "primary_text_color" => "#ffffff",
        "surface_color" => "#11141a",
        "background_color" => "#0b0d10",
        "border_color" => "#272c38",
        "text_color" => "#f3f4f6",
        "muted_text_color" => "#9ca3af"
      }
    },
    "paper" => {
      label: "Warm Paper",
      colors: {
        "primary_color" => "#111318",
        "primary_text_color" => "#ffffff",
        "surface_color" => "#ffffff",
        "background_color" => "#faf9f6",
        "border_color" => "#e5e2dc",
        "text_color" => "#111318",
        "muted_text_color" => "#525866"
      }
    }
  }.freeze
  HEX_COLOR_FORMAT = /\A#(?:[0-9a-fA-F]{3}|[0-9a-fA-F]{6})\z/
  WIDGET_FONTS = {
    "system" => { label: "System Default (Inter / Sans)", google_family: nil },
    "inter" => { label: "Inter", google_family: "Inter:wght@400;500;600;700" },
    "plus_jakarta_sans" => { label: "Plus Jakarta Sans", google_family: "Plus+Jakarta+Sans:wght@400;500;600;700" },
    "dm_sans" => { label: "DM Sans", google_family: "DM+Sans:wght@400;500;600;700" },
    "georgia" => { label: "Georgia Serif", google_family: nil },
    "jetbrains_mono" => { label: "JetBrains Mono", google_family: "JetBrains+Mono:wght@400;500;600" }
  }.freeze

  has_public_uid prefix: "app"
  before_validation :assign_default_slug, on: :create

  belongs_to :plan, optional: true
  belongs_to :approved_by_admin, class_name: "PlatformAdmin", optional: true

  has_many :app_memberships, dependent: :destroy
  has_many :contacts, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :messages, dependent: :destroy
  has_many :tags, dependent: :destroy
  has_many :saved_replies, dependent: :destroy
  has_many :data_tools, dependent: :destroy
  has_many :articles, dependent: :destroy
  has_many :agent_notifications, dependent: :destroy
  has_many :agents, dependent: :destroy
  has_many :chunks, dependent: :destroy
  has_many :promotional_campaigns, dependent: :destroy
  has_many :audit_logs, dependent: :nullify

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9\-_]+\z/ }
  validates :approval_status, presence: true, inclusion: { in: APPROVAL_STATUSES }
  validate :validate_widget_branding

  scope :approved, -> { where(approval_status: "approved", active: true) }
  scope :pending_approval, -> { where(approval_status: "pending") }

  def approved?
    approval_status == "approved" && active?
  end

  def active_plan
    plan || Plan.find_by(slug: "starter")
  end

  def ai_bot_allowed?
    plan_ok = active_plan.nil? || active_plan.ai_bot_enabled?
    plan_ok && feature_enabled?(:ai_bot_enabled)
  end

  def data_tools_allowed?
    return true if active_plan.nil?

    active_plan.data_tools_enabled?
  end

  def self_service_data_tools_enabled?
    flags = feature_flags || {}
    ActiveModel::Type::Boolean.new.cast(flags["self_service_data_tools_enabled"])
  end

  FEATURES = %w[
    ai_bot_enabled
    widget_enabled
    help_center_enabled
    email_notifications_enabled
    urgent_handoff_alerts_enabled
  ].freeze

  def feature_enabled?(key)
    flags = feature_flags || {}
    return true unless flags.key?(key.to_s)

    ActiveModel::Type::Boolean.new.cast(flags[key.to_s])
  end

  def chat_prefix
    cleaned = name.to_s.gsub(/[^a-zA-Z0-9]/, "")
    cleaned.first(3).upcase.presence || "SUP"
  end

  def widget_primary_color
    widget_color(:primary_color)
  end

  def widget_color(key)
    k = key.to_s
    default = DEFAULT_WIDGET_COLORS.fetch(k, DEFAULT_WIDGET_COLOR)
    raw = branding&.dig(k).to_s.strip
    raw.match?(HEX_COLOR_FORMAT) ? raw : default
  end

  def widget_colors
    DEFAULT_WIDGET_COLORS.keys.each_with_object({}) do |key, map|
      map[key] = widget_color(key)
    end
  end

  def widget_font_family
    raw = branding&.dig("font_family").to_s.strip
    WIDGET_FONTS.key?(raw) ? raw : "system"
  end

  def widget_google_font_url
    family = WIDGET_FONTS.dig(widget_font_family, :google_family)
    return nil if family.blank?

    "https://fonts.googleapis.com/css2?family=#{family}&display=swap"
  end

  private

  def validate_widget_branding
    DEFAULT_WIDGET_COLORS.each_key do |key|
      raw_color = branding&.dig(key).to_s.strip
      if raw_color.present? && !raw_color.match?(HEX_COLOR_FORMAT)
        errors.add(:base, "Widget #{key.humanize.downcase} must be a valid hex color like #0f172a")
      end
    end

    raw_font = branding&.dig("font_family").to_s.strip
    if raw_font.present? && !WIDGET_FONTS.key?(raw_font)
      errors.add(:base, "Widget font family is not supported")
    end
  end

  def assign_default_slug
    return if slug.present? || name.blank?

    base = name.to_s.parameterize.presence || "app"
    self.slug = "#{base}-#{SecureRandom.hex(3)}"
  end
end
