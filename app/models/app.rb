class App < ApplicationRecord
  include PublicUid

  APPROVAL_STATUSES = %w[pending approved rejected].freeze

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
  has_many :audit_logs, dependent: :nullify

  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9\-_]+\z/ }
  validates :approval_status, presence: true, inclusion: { in: APPROVAL_STATUSES }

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

  private

  def assign_default_slug
    return if slug.present? || name.blank?

    base = name.to_s.parameterize.presence || "app"
    self.slug = "#{base}-#{SecureRandom.hex(3)}"
  end
end
