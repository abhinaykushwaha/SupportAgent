class PlatformAdmin < ApplicationRecord
  has_secure_password

  has_many :platform_admin_sessions, dependent: :destroy
  has_many :approved_apps, class_name: "App", foreign_key: :approved_by_admin_id, dependent: :nullify

  validates :email, presence: true, uniqueness: { case_sensitive: false }, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :name, presence: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  def ensure_otp_secret!
    return otp_secret if otp_secret.present?

    update!(otp_secret: ROTP::Base32.random)
    otp_secret
  end

  def otp_provisioning_uri(issuer: "SupportDeskAdmin")
    return nil if otp_secret.blank?

    ROTP::TOTP.new(otp_secret, issuer: issuer).provisioning_uri(email)
  end

  def verify_otp(code)
    return false if otp_secret.blank? || code.blank?

    totp = ROTP::TOTP.new(otp_secret)
    totp.verify(code.to_s.strip, drift_behind: 30, drift_ahead: 30).present?
  end
end
