class Article < ApplicationRecord
  include PublicUid

  STATUSES = %w[draft published].freeze

  has_public_uid prefix: "art"
  before_validation :assign_default_slug, on: :create

  belongs_to :app
  belongs_to :author, class_name: "Agent", optional: true
  has_many :chunks, dependent: :destroy

  validates :app_id, presence: true
  validates :title, presence: true
  validates :slug, presence: true, uniqueness: { scope: [ :app_id, :locale ] }
  validates :locale, presence: true
  validates :body, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES }

  scope :for_app, ->(app_id) { where(app_id: app_id) }

  private

  def assign_default_slug
    return if slug.present? || title.blank?

    base = title.to_s.parameterize.presence || "article"
    self.slug = "#{base}-#{SecureRandom.hex(3)}"
  end
  scope :published, -> { where(status: "published") }
end
