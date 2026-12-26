module Admin
  class AppsController < Admin::BaseController
    def index
      @apps, @pagination = paginate(App.includes(:plan).order(:name), per_page: 25)
    end

    def new
      @app = App.new(active: true, approval_status: "approved")
      @plans = Plan.catalog
    end

    def create
      @app = App.new(processed_app_params.merge(
        approval_status: "approved",
        approved_at: Time.current,
        approved_by_admin: Current.platform_admin
      ))

      if @app.save
        AuditLog.create!(
          app: @app,
          actor_type: "PlatformAdmin",
          actor_id: Current.platform_admin.id,
          action: "admin.app_created",
          target_type: "App",
          target_id: @app.id,
          created_at: Time.current
        )
        redirect_to edit_admin_app_path(@app), notice: "App registered. Configure keys and agents below."
      else
        @plans = Plan.catalog
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @app = App.find_param!(params[:id])
      @plans = Plan.catalog(include_inactive: true)
      @data_tools = @app.data_tools.order(:name)
      @memberships = @app.app_memberships.includes(:agent).order(:created_at)
      @available_agents = Agent.where(active: true).where.not(id: @app.agent_ids).order(:name)
    end

    def update
      @app = App.find_param!(params[:id])
      previous_plan_id = @app.plan_id

      if @app.update(processed_app_params)
        action_name = @app.plan_id != previous_plan_id ? "admin.app_plan_changed" : "admin.app_updated"
        AuditLog.create!(
          app: @app,
          actor_type: "PlatformAdmin",
          actor_id: Current.platform_admin.id,
          action: action_name,
          target_type: "App",
          target_id: @app.id,
          metadata: { plan_id: @app.plan_id.to_s },
          created_at: Time.current
        )
        redirect_to edit_admin_app_path(@app), notice: "App updated (Plan: #{@app.active_plan&.name || 'Default'})."
      else
        @plans = Plan.catalog(include_inactive: true)
        @data_tools = @app.data_tools.order(:name)
        @memberships = @app.app_memberships.includes(:agent).order(:created_at)
        @available_agents = Agent.where(active: true).where.not(id: @app.agent_ids).order(:name)
        render :edit, status: :unprocessable_entity
      end
    end

    def approve
      @app = App.find_param!(params[:id])
      @app.update!(
        approval_status: "approved",
        active: true,
        approved_at: Time.current,
        approved_by_admin: Current.platform_admin,
        rejection_reason: nil
      )

      AuditLog.create!(
        app: @app,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: "admin.app_approved",
        target_type: "App",
        target_id: @app.id,
        created_at: Time.current
      )

      redirect_to admin_root_path, notice: "#{@app.name} approved and activated."
    end

    def reject
      @app = App.find_param!(params[:id])
      @app.update!(
        approval_status: "rejected",
        active: false,
        rejection_reason: params[:rejection_reason].to_s.strip.presence || "Did not meet registration requirements."
      )

      AuditLog.create!(
        app: @app,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: "admin.app_rejected",
        target_type: "App",
        target_id: @app.id,
        created_at: Time.current
      )

      redirect_to admin_root_path, notice: "#{@app.name} rejected."
    end

    def rotate_signing_key
      @app = App.find_param!(params[:id])
      ec = OpenSSL::PKey::EC.generate("prime256v1")
      @app.update!(
        data_api_private_key_pem: ec.to_pem,
        data_api_public_key_pem: ec.public_to_pem
      )

      AuditLog.create!(
        app: @app,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: "admin.app_key_rotated",
        target_type: "App",
        target_id: @app.id,
        created_at: Time.current
      )

      redirect_to edit_admin_app_path(@app), notice: "ES256 Data API signing keypair rotated."
    end

    private

    def app_params
      params.require(:app).permit(
        :name, :slug, :plan_id, :signing_public_key, :data_api_base_url,
        :ai_instructions, :active, :allowed_domains_text, :welcome_text, :primary_color
      )
    end

    def processed_app_params
      raw = app_params.to_h
      domains_text = raw.delete("allowed_domains_text")
      welcome = raw.delete("welcome_text")
      color = raw.delete("primary_color")

      if domains_text
        raw["allowed_domains"] = domains_text.split(/[\n,]+/).map(&:strip).reject(&:blank?).uniq
      end

      if welcome || color
        existing_branding = @app&.branding || {}
        raw["branding"] = existing_branding.merge(
          "welcome_text" => welcome.to_s.strip.presence || existing_branding["welcome_text"],
          "primary_color" => color.to_s.strip.presence || existing_branding["primary_color"] || "#0f172a"
        ).compact
      end

      raw
    end
  end
end
