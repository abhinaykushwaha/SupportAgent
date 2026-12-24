module Api
  module V1
    class WidgetSessionsController < ActionController::API
      rate_limit to: 30, within: 1.minute, only: :create, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

      def create
        result = WidgetAuth::VerifyTokenService.new(
          app_slug: params[:app_slug],
          token: params[:token]
        ).call

        render json: {
          widget_token: result[:widget_token],
          expires_at: result[:expires_at].iso8601,
          contact_id: result[:contact].id
        }, status: :created
      rescue WidgetAuth::VerifyTokenService::VerificationError => e
        render json: { error: e.message }, status: :unauthorized
      end
    end
  end
end
