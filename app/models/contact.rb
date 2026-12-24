class Contact < ApplicationRecord
  belongs_to :app
  has_many :conversations, dependent: :destroy

  validates :app_id, presence: true
  validates :external_user_id, uniqueness: { scope: :app_id }, allow_nil: true
  validates :locale, presence: true

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
