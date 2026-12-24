require "digest"
require "securerandom"

class WidgetSession < ApplicationRecord
  SESSION_TTL = 2.hours

  belongs_to :app
  belongs_to :contact

  validates :app_id, presence: true
  validates :token_digest, presence: true, uniqueness: true
  validates :expires_at, presence: true

  scope :active, -> { where("expires_at > ?", Time.current) }
  scope :for_app, ->(app_id) { where(app_id: app_id) }

  def self.digest(raw_token)
    Digest::SHA256.hexdigest(raw_token.to_s)
  end

  def self.issue_for(app:, contact:)
    raw_token = SecureRandom.urlsafe_base64(32)
    session = create!(
      app: app,
      contact: contact,
      token_digest: digest(raw_token),
      expires_at: SESSION_TTL.from_now
    )
    [ session, raw_token ]
  end

  def self.find_active_by_token(raw_token)
    return nil if raw_token.blank?

    active.includes(:app, :contact).find_by(token_digest: digest(raw_token))
  end
end
