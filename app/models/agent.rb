class Agent < ApplicationRecord
  ROLES = %w[admin agent].freeze

  has_secure_password

  has_many :app_memberships, dependent: :destroy
  has_many :apps, through: :app_memberships
  has_many :assigned_conversations, class_name: "Conversation", foreign_key: :assigned_agent_id, dependent: :nullify
  has_many :notes, dependent: :destroy
  has_many :articles, foreign_key: :author_id, dependent: :nullify

  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true
  validates :role, presence: true, inclusion: { in: ROLES }

  normalizes :email, with: ->(email) { email.strip.downcase }

  def admin?
    role == "admin"
  end
end
