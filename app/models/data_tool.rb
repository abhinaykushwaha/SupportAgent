class DataTool < ApplicationRecord
  belongs_to :app

  validates :app_id, presence: true
  validates :name, presence: true, uniqueness: { scope: :app_id }, format: { with: /\A[a-z0-9_]+\z/ }
  validate :allowed_fields_must_be_strings

  scope :for_app, ->(app_id) { where(app_id: app_id) }
  scope :active, -> { where(active: true) }

  private

  def allowed_fields_must_be_strings
    unless allowed_fields.is_a?(Array) && allowed_fields.all? { |f| f.is_a?(String) && f.present? }
      errors.add(:allowed_fields, "must be an array of non-empty strings")
    end
  end
end
