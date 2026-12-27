module Campaigns
  class ResolverService
    IGNORED_COUNTRY_CODES = %w[XX T1].freeze

    def initialize(now: Time.current)
      @now = now
    end

    def call(request:, app: nil, preview_allowed: false)
      country = detect_country(request, preview_allowed: preview_allowed)
      campaign = resolve_campaign(
        app: app,
        country: country,
        preview_campaign_id: preview_allowed ? request.params[:preview_campaign_id].presence : nil
      )

      { campaign: campaign, country: country, preview: preview_allowed && (request.params[:preview_campaign_id].present? || request.params[:preview_country].present?) }
    end

    def detect_country(request, preview_allowed: false)
      if preview_allowed && request.params[:preview_country].present?
        code = normalize_country_code(request.params[:preview_country])
        return code if code.present?
      end

      header_code = request.headers["CF-IPCountry"].presence || request.headers["X-Country-Code"].presence
      normalize_country_code(header_code) || "ALL"
    end

    private

    def normalize_country_code(raw)
      code = raw.to_s.strip.upcase
      return "ALL" if code == "ALL"
      return nil if IGNORED_COUNTRY_CODES.include?(code)
      return code if code.match?(/\A[A-Z]{2}\z/)

      nil
    end

    def resolve_campaign(app:, country:, preview_campaign_id:)
      base_scope = if app
        PromotionalCampaign.for_app(app.id)
      else
        PromotionalCampaign.joins(:app).merge(App.approved)
      end

      if preview_campaign_id.present?
        preview = find_campaign_by_param(base_scope, preview_campaign_id)
        return preview if preview
      end

      base_scope
        .currently_live(@now)
        .ordered_by_priority
        .to_a
        .find { |campaign| campaign.matches_country?(country) }
    end

    def find_campaign_by_param(scope, raw_id)
      if raw_id.to_s.start_with?("cmp_")
        scope.find_by(public_uid: raw_id.to_s)
      elsif raw_id.to_s.match?(/\A\d+\z/)
        scope.find_by(id: raw_id.to_i)
      end
    end
  end
end
