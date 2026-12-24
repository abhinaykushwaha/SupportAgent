require "digest"
require "securerandom"

class AgentSession < ApplicationRecord
  SESSION_TTL = 12.hours

  belongs_to :agent

  validates :token_digest, presence: true, uniqueness: true
  validates :expires_at, presence: true

  scope :active, -> { where("expires_at > ?", Time.current) }

  def self.digest(raw_token)
    Digest::SHA256.hexdigest(raw_token.to_s)
  end

  def self.issue_for(agent:, ip_address: nil, user_agent: nil, otp_verified: false)
    raw_token = SecureRandom.urlsafe_base64(32)
    session = create!(
      agent: agent,
      token_digest: digest(raw_token),
      ip_address: ip_address,
      user_agent: user_agent.to_s.truncate(255),
      otp_verified: otp_verified,
      expires_at: SESSION_TTL.from_now
    )
    [ session, raw_token ]
  end

  def self.find_active_by_token(raw_token)
    return nil if raw_token.blank?

    active.includes(:agent).find_by(token_digest: digest(raw_token))
  end
end
