module Ai
  class Redactor
    PATTERNS = [
      # Bearer / JWT / API keys (Groq gsk_, OpenAI sk-, JWT eyJ...)
      [ /\bBearer\s+[A-Za-z0-9\-._~+\/]+=*/i, "Bearer [REDACTED_TOKEN]" ],
      [ /\b(?:gsk|sk|pk|rk)_[A-Za-z0-9]{16,}\b/, "[REDACTED_API_KEY]" ],
      [ /\beyJ[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\b/, "[REDACTED_JWT]" ],
      # Passwords / PINs in text
      [ /\b(password|passcode|passwd|pin)\s*(?:is|:|=)\s*\S+/i, '\1: [REDACTED_SECRET]' ],
      # OTP / 6-digit verification codes
      [ /\b(otp|code|verification code)\s*(?:is|:|=)?\s*\d{4,8}\b/i, '\1 [REDACTED_OTP]' ],
      # Credit/debit card numbers (13-19 digits with optional spaces/dashes)
      [ /\b(?:\d[ -]*?){13,19}\b/, "[REDACTED_CARD]" ]
    ].freeze

    def self.redact(text)
      result = text.to_s.dup
      PATTERNS.each do |pattern, replacement|
        result.gsub!(pattern, replacement)
      end
      result
    end
  end
end
