class Plan < ApplicationRecord
  DEFAULT_PLANS = {
    "starter" => {
      name: "Starter",
      tagline: "For early products testing live widget support.",
      price_monthly_inr: 0,
      max_agents: 2,
      max_monthly_conversations: 500,
      ai_bot_enabled: false,
      data_tools_enabled: false,
      email_threading_enabled: true,
      popular: false,
      position: 1
    },
    "growth" => {
      name: "Growth",
      tagline: "Multilingual AI bot, safety layers, and pgvector help center.",
      price_monthly_inr: 1499,
      max_agents: 10,
      max_monthly_conversations: 10_000,
      ai_bot_enabled: true,
      data_tools_enabled: true,
      email_threading_enabled: true,
      popular: true,
      position: 2
    },
    "scale" => {
      name: "Scale",
      tagline: "High-volume apps with unlimited agents and priority SLA.",
      price_monthly_inr: 4999,
      max_agents: 100,
      max_monthly_conversations: 100_000,
      ai_bot_enabled: true,
      data_tools_enabled: true,
      email_threading_enabled: true,
      popular: false,
      position: 3
    }
  }.freeze

  has_many :apps, dependent: :nullify

  before_validation :normalize_slug

  validates :slug, presence: true, uniqueness: { case_sensitive: false }, format: { with: /\A[a-z0-9_]+\z/ }
  validates :name, presence: true
  validates :price_monthly_inr, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :max_agents, numericality: { only_integer: true, greater_than_or_equal_to: 1 }
  validates :max_monthly_conversations, numericality: { only_integer: true, greater_than_or_equal_to: 1 }

  scope :ordered, -> { order(:position, :price_monthly_inr, :id) }
  scope :active_only, -> { where(active: true) }

  def self.seed_defaults!
    return unless table_exists?

    DEFAULT_PLANS.each do |slug, attrs|
      find_or_create_by!(slug: slug) do |p|
        p.assign_attributes(attrs.merge(active: true))
      end
    end
  end

  def self.catalog(include_inactive: false)
    seed_defaults! if table_exists? && count.zero?
    rel = include_inactive ? ordered : active_only.ordered
    rel.to_a
  end

  private

  def normalize_slug
    base = slug.presence || name
    self.slug = base.to_s.downcase.strip.gsub(/[^a-z0-9]+/, "_").gsub(/\A_+|_+\z/, "")
  end
end
