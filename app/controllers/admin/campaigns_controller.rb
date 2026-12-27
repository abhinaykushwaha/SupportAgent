module Admin
  class CampaignsController < Admin::BaseController
    before_action :load_campaign, only: %i[edit update destroy toggle_active]
    before_action :load_apps, only: %i[new create edit update]

    def index
      scope = PromotionalCampaign.includes(:app).ordered_by_priority
      scope = scope.where(app_id: params[:app_id]) if params[:app_id].present?
      @apps = App.order(:name)
      @campaigns, @pagination = paginate(scope, per_page: 25)
    end

    def new
      @campaign = PromotionalCampaign.new(
        app: @apps.first,
        occasion_type: "christmas",
        theme_preset: "winter_frost",
        target_countries: [ "ALL" ],
        active: true,
        priority: 10,
        show_top_banner: true,
        enable_marquee: true,
        show_countdown: true,
        enable_3d_atmosphere: true,
        starts_at: Time.current.change(min: 0),
        ends_at: 7.days.from_now.change(min: 0)
      )
    end

    def create
      @campaign = PromotionalCampaign.new(processed_campaign_params)

      if @campaign.save
        log_audit("admin.campaign_created", @campaign)
        redirect_to admin_campaigns_path, notice: "Campaign '#{@campaign.name}' created."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @campaign.update(processed_campaign_params)
        log_audit("admin.campaign_updated", @campaign)
        redirect_to admin_campaigns_path, notice: "Campaign '#{@campaign.name}' updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def toggle_active
      @campaign.update!(active: !@campaign.active?)
      log_audit(@campaign.active? ? "admin.campaign_activated" : "admin.campaign_paused", @campaign)
      notice_text = "#{@campaign.name} is now #{@campaign.active? ? 'active' : 'paused'}."

      respond_to do |format|
        format.turbo_stream do
          render turbo_stream: [
            turbo_stream.replace(
              ActionView::RecordIdentifier.dom_id(@campaign),
              partial: "admin/campaigns/campaign_row",
              locals: { campaign: @campaign }
            ),
            turbo_stream.replace(
              "toast-region",
              partial: "shared/turbo_toast",
              locals: { type: :notice, text: notice_text, surface: "obsidian" }
            )
          ]
        end
        format.html { redirect_to admin_campaigns_path, notice: notice_text }
      end
    end

    def destroy
      name = @campaign.name
      log_audit("admin.campaign_deleted", @campaign)
      @campaign.destroy!
      redirect_to admin_campaigns_path, notice: "Campaign '#{name}' deleted."
    end

    private

    def load_campaign
      @campaign = PromotionalCampaign.find_param!(params[:id])
    end

    def load_apps
      @apps = App.order(:name)
    end

    def campaign_params
      params.require(:promotional_campaign).permit(
        :app_id, :name, :occasion_type, :theme_preset, :headline, :subtext,
        :discount_code, :cta_label, :cta_url, :starts_at, :ends_at,
        :active, :priority, :show_top_banner, :enable_marquee, :show_countdown,
        :enable_3d_atmosphere, :accent_color, target_countries: []
      )
    end

    def processed_campaign_params
      raw = campaign_params.to_h
      raw["target_countries"] = Array(raw["target_countries"]).reject(&:blank?).presence || [ "ALL" ]
      if raw["target_countries"].include?("ALL")
        raw["target_countries"] = [ "ALL" ]
      end
      raw
    end

    def log_audit(action, campaign)
      AuditLog.create!(
        app_id: campaign.app_id,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: action,
        target_type: "PromotionalCampaign",
        target_id: campaign.id,
        metadata: {
          name: campaign.name,
          occasion_type: campaign.occasion_type,
          theme_preset: campaign.theme_preset,
          active: campaign.active.to_s,
          countries: Array(campaign.target_countries).join(",")
        },
        ip_address: request.remote_ip,
        created_at: Time.current
      )
    end
  end
end
