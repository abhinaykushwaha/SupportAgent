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
      @app = App.new(app_params)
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
        redirect_to admin_apps_path, notice: "App registered."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @app = App.find(params[:id])
      authorize @app
      @data_tools = @app.data_tools.order(:name)
    end

    def update
      @app = App.find(params[:id])
      authorize @app

      if @app.update(app_params)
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
      params.require(:app).permit(:name, :slug, :signing_public_key, :data_api_base_url, :ai_instructions, :active)
    end
  end
end
