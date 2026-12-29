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
      load_edit_context
    end

    def update
      @app = App.find_param!(params[:id])
      previous_plan_id = @app.plan_id
      previous_self_service = @app.self_service_data_tools_enabled?

      if @app.update(processed_app_params)
        action_name = @app.plan_id != previous_plan_id ? "admin.app_plan_changed" : "admin.app_updated"
        metadata = { plan_id: @app.plan_id.to_s }
        if @app.self_service_data_tools_enabled? != previous_self_service
          metadata[:self_service_data_tools_enabled] = @app.self_service_data_tools_enabled?.to_s
        end
        AuditLog.create!(
          app: @app,
          actor_type: "PlatformAdmin",
          actor_id: Current.platform_admin.id,
          action: action_name,
          target_type: "App",
          target_id: @app.id,
          metadata: metadata,
          created_at: Time.current
        )
        redirect_to edit_admin_app_path(@app), notice: "App updated (Plan: #{@app.active_plan&.name || 'Default'})."
      else
        load_edit_context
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

    def generate_widget_signing_key
      @app = App.find_param!(params[:id])
      ec = OpenSSL::PKey::EC.generate("prime256v1")
      @app.update!(signing_public_key: ec.public_to_pem)

      AuditLog.create!(
        app: @app,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: "admin.app_widget_key_generated",
        target_type: "App",
        target_id: @app.id,
        created_at: Time.current
      )

      load_edit_context
      @generated_widget_private_key = ec.to_pem
      response.headers["Cache-Control"] = "no-store"
      flash.now[:notice] = "Widget ES256 keypair generated. Copy the private key now — it is shown only once."
      render :edit
    end

    private

    def load_edit_context
      @plans = Plan.catalog(include_inactive: true)
      @data_tools = @app.data_tools.order(:name)
      @memberships = @app.app_memberships.includes(:agent).order(:created_at)
      @available_agents = Agent.where(app_id: @app.id, active: true)
                               .where.not(id: @app.app_memberships.select(:agent_id))
                               .order(:name)
    end

    def app_params
      params.require(:app).permit(
        :name, :slug, :plan_id, :signing_public_key, :data_api_base_url,
        :ai_instructions, :active, :allowed_domains_text, :welcome_text,
        *App::DEFAULT_WIDGET_COLORS.keys.map(&:to_sym),
        :font_family, :self_service_data_tools_enabled
      )
    end

    def processed_app_params
      raw = app_params.to_h
      domains_text = raw.delete("allowed_domains_text")
      welcome = raw.delete("welcome_text")
      font_family = raw.delete("font_family")
      self_service_flag = raw.delete("self_service_data_tools_enabled")
      submitted_colors = App::DEFAULT_WIDGET_COLORS.keys.each_with_object({}) do |key, acc|
        acc[key] = raw.delete(key) if raw.key?(key)
      end

      if domains_text
        raw["allowed_domains"] = domains_text.split(/[\n,]+/).map(&:strip).reject(&:blank?).uniq
      end

      if welcome || font_family || submitted_colors.any?
        existing_branding = @app&.branding || {}
        merged = existing_branding.merge(
          "welcome_text" => welcome.to_s.strip.presence || existing_branding["welcome_text"],
          "font_family" => font_family.nil? ? (existing_branding["font_family"] || "system") : (font_family.to_s.strip.presence || "system")
        )
        App::DEFAULT_WIDGET_COLORS.each do |color_key, default_hex|
          if submitted_colors.key?(color_key)
            merged[color_key] = submitted_colors[color_key].to_s.strip.presence || default_hex
          else
            merged[color_key] ||= default_hex
          end
        end
        raw["branding"] = merged.compact
      end

      unless self_service_flag.nil?
        existing_flags = (@app&.feature_flags || {}).dup
        existing_flags["self_service_data_tools_enabled"] = ActiveModel::Type::Boolean.new.cast(self_service_flag)
        raw["feature_flags"] = existing_flags
      end

      raw
    end
  end
end
