module Admin
  class AppsController < ApplicationController
    def index
      authorize App, :create?
      @apps = App.order(:name)
    end

    def new
      @app = App.new(active: true)
      authorize @app
    end

    def create
      @app = App.new(processed_app_params)
      authorize @app

      if @app.save
        AuditLog.create!(
          app: @app,
          actor_type: "Agent",
          actor_id: Current.agent.id,
          action: "admin.app_created",
          target_type: "App",
          target_id: @app.id,
          created_at: Time.current
        )
        redirect_to edit_admin_app_path(@app), notice: "App registered. Configure keys and agents below."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @app = App.find(params[:id])
      authorize @app
      @data_tools = @app.data_tools.order(:name)
      @memberships = @app.app_memberships.includes(:agent).order(:created_at)
      @available_agents = Agent.where(active: true).where.not(id: @app.agent_ids).order(:name)
    end

    def update
      @app = App.find(params[:id])
      authorize @app

      if @app.update(processed_app_params)
        AuditLog.create!(
          app: @app,
          actor_type: "Agent",
          actor_id: Current.agent.id,
          action: "admin.app_updated",
          target_type: "App",
          target_id: @app.id,
          created_at: Time.current
        )
        redirect_to edit_admin_app_path(@app), notice: "App updated."
      else
        @data_tools = @app.data_tools.order(:name)
        @memberships = @app.app_memberships.includes(:agent).order(:created_at)
        @available_agents = Agent.where(active: true).where.not(id: @app.agent_ids).order(:name)
        render :edit, status: :unprocessable_entity
      end
    end

    def rotate_signing_key
      @app = App.find(params[:id])
      authorize @app, :update?

      ec = OpenSSL::PKey::EC.generate("prime256v1")
      @app.update!(
        data_api_private_key_pem: ec.to_pem,
        data_api_public_key_pem: ec.public_to_pem
      )

      AuditLog.create!(
        app: @app,
        actor_type: "Agent",
        actor_id: Current.agent.id,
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
        :name, :slug, :signing_public_key, :data_api_base_url,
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
