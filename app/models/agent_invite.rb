require "digest"
require "securerandom"

class AgentInvite < ApplicationRecord
  INVITE_TTL = 48.hours

  belongs_to :app, optional: true
  belongs_to :invited_by, class_name: "Agent"

  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP }
  validates :role, presence: true, inclusion: { in: Agent::ROLES }
  validates :token_digest, presence: true, uniqueness: true
  validates :expires_at, presence: true

  normalizes :email, with: ->(email) { email.strip.downcase }

  scope :pending, -> { where(accepted_at: nil).where("expires_at > ?", Time.current) }

  def self.digest(raw_token)
    Digest::SHA256.hexdigest(raw_token.to_s)
  end

  def self.issue(email:, role:, invited_by:, app: nil)
    raw_token = SecureRandom.urlsafe_base64(32)
    invite = create!(
      email: email,
      role: role,
      invited_by: invited_by,
      app: app,
      token_digest: digest(raw_token),
      expires_at: INVITE_TTL.from_now
    )
    [ invite, raw_token ]
  end

  def self.find_pending_by_token(raw_token)
    return nil if raw_token.blank?

    pending.find_by(token_digest: digest(raw_token))
  end

  def accept!(name:, password:)
    raise ActiveRecord::RecordInvalid, self if app.blank?

    transaction do
      agent = Agent.create!(app: app, email: email, name: name, password: password, role: role)
      AppMembership.create!(app: app, agent: agent, role: role)
      update!(accepted_at: Time.current)
      agent
    end
  end
end
