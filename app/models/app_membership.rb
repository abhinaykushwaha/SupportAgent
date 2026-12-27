class AppMembership < ApplicationRecord
  ROLES = %w[admin agent].freeze

  belongs_to :app
  belongs_to :agent

  validates :role, presence: true, inclusion: { in: ROLES }
  validates :agent_id, uniqueness: { scope: :app_id }
  validate :agent_belongs_to_same_app

  private

  def agent_belongs_to_same_app
    return if agent.blank? || app_id.blank?
    return if agent.app_id == app_id

    errors.add(:agent, "belongs to another app and cannot be assigned here")
  end
end
