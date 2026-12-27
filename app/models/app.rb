class App < ApplicationRecord
  include PublicUid

  APPROVAL_STATUSES = %w[pending approved rejected].freeze
  DEFAULT_WIDGET_COLOR = "#0f172a".freeze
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
  has_many :agents, through: :app_memberships
  has_many :contacts, dependent: :destroy
  has_many :conversations, dependent: :destroy
  has_many :messages, dependent: :destroy
  has_many :tags, dependent: :destroy
  has_many :saved_replies, dependent: :destroy
  has_many :data_tools, dependent: :destroy
  has_many :articles, dependent: :destroy
  has_many :agent_notifications, dependent: :destroy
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
    raw = branding&.dig("primary_color").to_s.strip
    raw.match?(HEX_COLOR_FORMAT) ? raw : DEFAULT_WIDGET_COLOR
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
    raw_color = branding&.dig("primary_color").to_s.strip
    if raw_color.present? && !raw_color.match?(HEX_COLOR_FORMAT)
      errors.add(:base, "Widget theme color must be a valid hex color like #0f172a")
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
