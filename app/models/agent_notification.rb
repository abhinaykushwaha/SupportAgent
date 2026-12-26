class AgentNotification < ApplicationRecord
  include PublicUid

  belongs_to :app
  belongs_to :agent
  belongs_to :conversation

  has_public_uid prefix: "ntf"

  validates :app_id, presence: true
  validates :title, presence: true
  validates :kind, presence: true

  scope :for_agent, ->(agent) { where(agent_id: agent.id) }
  scope :unread, -> { where(read_at: nil) }
  scope :read, -> { where.not(read_at: nil) }

  def read?
    read_at.present?
  end

  def mark_read!
    update!(read_at: Time.current) if read_at.nil?
  end

  def mark_unread!
    update!(read_at: nil) if read_at.present?
  end
end
