require "test_helper"

class WidgetAuthVerifyTokenServiceTest < ActiveSupport::TestCase
  setup do
    @ec_key = OpenSSL::PKey::EC.generate("prime256v1")
    @other_key = OpenSSL::PKey::EC.generate("prime256v1")

    @app = App.create!(
      name: "Social App",
      slug: "social-app",
      signing_public_key: @ec_key.public_to_pem,
      active: true
    )
  end

  test "issues widget session for valid short-lived ES256 token" do
    now = Time.current.to_i
    token = JWT.encode(
      { sub: "user_123", app_id: "social-app", name: "Fake User", iat: now, exp: now + 300 },
      @ec_key,
      "ES256"
    )

    result = WidgetAuth::VerifyTokenService.new(app_slug: "social-app", token: token).call

    assert result[:widget_token].present?
    assert result[:contact].verified?
    assert_equal "user_123", result[:contact].external_user_id
    assert_equal @app.id, result[:contact].app_id
  end

  test "rejects expired token" do
    now = Time.current.to_i - 600
    token = JWT.encode({ sub: "user_123", iat: now, exp: now + 60 }, @ec_key, "ES256")

    assert_raises(WidgetAuth::VerifyTokenService::VerificationError) do
      WidgetAuth::VerifyTokenService.new(app_slug: "social-app", token: token).call
    end
  end

  test "rejects token with lifetime over 10 minutes" do
    now = Time.current.to_i
    token = JWT.encode({ sub: "user_123", iat: now, exp: now + 3600 }, @ec_key, "ES256")

    assert_raises(WidgetAuth::VerifyTokenService::VerificationError) do
      WidgetAuth::VerifyTokenService.new(app_slug: "social-app", token: token).call
    end
  end

  test "rejects token signed with wrong key" do
    now = Time.current.to_i
    token = JWT.encode({ sub: "user_123", iat: now, exp: now + 300 }, @other_key, "ES256")

    assert_raises(WidgetAuth::VerifyTokenService::VerificationError) do
      WidgetAuth::VerifyTokenService.new(app_slug: "social-app", token: token).call
    end
  end

  test "rejects cross-app token mismatch" do
    now = Time.current.to_i
    token = JWT.encode({ sub: "user_123", app_id: "other-app", iat: now, exp: now + 300 }, @ec_key, "ES256")

    assert_raises(WidgetAuth::VerifyTokenService::VerificationError) do
      WidgetAuth::VerifyTokenService.new(app_slug: "social-app", token: token).call
    end
  end
end
