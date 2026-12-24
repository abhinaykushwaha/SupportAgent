class AuditLog < ApplicationRecord
  belongs_to :app, optional: true

  validates :actor_type, presence: true
  validates :action, presence: true
  validates :created_at, presence: true

  scope :for_app, ->(app_id) { where(app_id: app_id) }
end
