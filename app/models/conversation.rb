class Conversation < ApplicationRecord
  include PublicUid

  STATUSES = %w[bot open pending resolved].freeze
  PRIORITIES = %w[low normal high critical].freeze
  CHANNELS = %w[widget email web_form].freeze

  has_public_uid prefix: "conv"

  belongs_to :app
  belongs_to :contact
  belongs_to :assigned_agent, class_name: "Agent", optional: true

  has_many :messages, dependent: :destroy
  has_many :agent_notifications, dependent: :destroy
  has_many :conversation_tags, dependent: :destroy
  has_many :tags, through: :conversation_tags
  has_many :notes, dependent: :destroy

  validates :app_id, presence: true
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :priority, presence: true, inclusion: { in: PRIORITIES }
  validates :channel, presence: true, inclusion: { in: CHANNELS }

  before_create :assign_email_thread_token

  scope :for_app, ->(app_id) { where(app_id: app_id) }

  def chat_number
    return "#{app&.chat_prefix || 'SUP'}-NEW" if id.blank?

    format("%s-%04d", app.chat_prefix, id)
  end

  private

  def assign_email_thread_token
    self.email_thread_token ||= SecureRandom.hex(16)
  end
end
