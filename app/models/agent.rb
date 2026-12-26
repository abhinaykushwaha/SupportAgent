class Agent < ApplicationRecord
  ROLES = %w[admin agent].freeze

  has_secure_password

  has_many :agent_sessions, dependent: :destroy
  has_many :agent_notifications, dependent: :destroy
  has_many :app_memberships, dependent: :destroy
  has_many :apps, through: :app_memberships
  has_many :assigned_conversations, class_name: "Conversation", foreign_key: :assigned_agent_id, dependent: :nullify
  has_many :notes, dependent: :destroy
  has_many :articles, foreign_key: :author_id, dependent: :nullify

  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true
  validates :role, presence: true, inclusion: { in: ROLES }

  normalizes :email, with: ->(email) { email.strip.downcase }

  FEATURES = %w[
    can_reply
    can_manage_articles
    can_view_reports
    notifications_enabled
  ].freeze

  def admin?
    role == "admin"
  end

  def feature_enabled?(key)
    flags = feature_flags || {}
    return true unless flags.key?(key.to_s)

    ActiveModel::Type::Boolean.new.cast(flags[key.to_s])
  end

  def ensure_otp_secret!
    return otp_secret if otp_secret.present?

    update!(otp_secret: ROTP::Base32.random)
    otp_secret
  end

  def otp_provisioning_uri(issuer: "SupportPlatform")
    return nil if otp_secret.blank?

    ROTP::TOTP.new(otp_secret, issuer: issuer).provisioning_uri(email)
  end

  def verify_otp(code)
    return false if otp_secret.blank? || code.blank?

    totp = ROTP::TOTP.new(otp_secret)
    totp.verify(code.to_s.strip, drift_behind: 30, drift_ahead: 30).present?
  end
end
