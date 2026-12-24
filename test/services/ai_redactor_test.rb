require "test_helper"

class AiRedactorTest < ActiveSupport::TestCase
  test "redacts passwords, OTPs, tokens, API keys, and card numbers" do
    input = "My password is MySecret99 and otp is 482910. Token Bearer abc.def.ghi and gsk_1234567890abcdef1234 card 4111-2222-3333-4444."
    redacted = Ai::Redactor.redact(input)

    assert_not_includes redacted, "MySecret99"
    assert_not_includes redacted, "482910"
    assert_not_includes redacted, "abc.def.ghi"
    assert_not_includes redacted, "gsk_1234567890abcdef1234"
    assert_not_includes redacted, "4111-2222-3333-4444"
    assert_includes redacted, "[REDACTED_SECRET]"
    assert_includes redacted, "[REDACTED_OTP]"
    assert_includes redacted, "[REDACTED_TOKEN]"
    assert_includes redacted, "[REDACTED_API_KEY]"
    assert_includes redacted, "[REDACTED_CARD]"
  end
end
