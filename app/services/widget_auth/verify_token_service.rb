module WidgetAuth
  class VerifyTokenService
    MAX_TOKEN_LIFETIME = 10.minutes.to_i

    class VerificationError < StandardError; end

    def initialize(app_slug:, token:)
      @app_slug = app_slug.to_s.strip
      @token = token.to_s.strip
    end

    def call
      app = App.find_by(slug: @app_slug, active: true)
      raise VerificationError, "Invalid or inactive app" if app.nil? || app.signing_public_key.blank?
      raise VerificationError, "Missing token" if @token.blank?

      payload = decode_jwt(app)
      validate_claims!(payload, app)

      contact = find_or_create_contact(app, payload)
      widget_session, raw_session_token = WidgetSession.issue_for(app: app, contact: contact)

      AuditLog.create!(
        app: app,
        actor_type: "Contact",
        actor_id: contact.id,
        action: "widget.session_created",
        target_type: "WidgetSession",
        target_id: widget_session.id,
        created_at: Time.current
      )

      {
        widget_session: widget_session,
        widget_token: raw_session_token,
        expires_at: widget_session.expires_at,
        contact: contact
      }
    end

    private

    def decode_jwt(app)
      public_key = OpenSSL::PKey::EC.new(app.signing_public_key)
      decoded, = JWT.decode(
        @token,
        public_key,
        true,
        {
          algorithm: "ES256",
          verify_expiration: true,
          verify_iat: true,
          required_claims: %w[sub exp iat]
        }
      )
      decoded
    rescue JWT::DecodeError, OpenSSL::PKey::ECError => e
      raise VerificationError, "Token verification failed: #{e.message}"
    end

    def validate_claims!(payload, app)
      if payload["sub"].blank?
        raise VerificationError, "Missing subject claim"
      end

      lifetime = payload["exp"].to_i - payload["iat"].to_i
      if lifetime <= 0 || lifetime > MAX_TOKEN_LIFETIME
        raise VerificationError, "Token lifetime exceeds maximum allowed"
      end

      if payload["app_id"].present? && payload["app_id"].to_s != app.slug
        raise VerificationError, "App mismatch"
      end
    end

    def find_or_create_contact(app, payload)
      contact = Contact.find_or_initialize_by(
        app_id: app.id,
        external_user_id: payload["sub"].to_s
      )
      contact.verified = true
      contact.name = payload["name"].to_s.truncate(120) if payload["name"].present?
      contact.email = payload["email"].to_s.strip.downcase if payload["email"].present?
      contact.locale = payload["locale"].to_s if payload["locale"].present?
      contact.save!
      contact
    end
  end
end
