class SavedReply < ApplicationRecord
  include PublicUid

  belongs_to :app

  has_public_uid prefix: "sr"

  validates :app_id, presence: true
  validates :title, presence: true
  validates :shortcut, presence: true, uniqueness: { scope: :app_id }, format: { with: /\A[a-z0-9\-_]+\z/ }
  validates :body, presence: true

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
