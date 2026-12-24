class AppMembership < ApplicationRecord
  ROLES = %w[admin agent].freeze

  belongs_to :app
  belongs_to :agent

  validates :role, presence: true, inclusion: { in: ROLES }
  validates :agent_id, uniqueness: { scope: :app_id }
end
