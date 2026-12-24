class Article < ApplicationRecord
  STATUSES = %w[draft published].freeze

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
  scope :published, -> { where(status: "published") }
end
