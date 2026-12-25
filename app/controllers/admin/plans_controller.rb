module Admin
  class PlansController < Admin::BaseController
    def index
      @plans = Plan.catalog(include_inactive: true)
    end

    def new
      @plan = Plan.new(active: true, position: Plan.count + 1)
    end

    def create
      @plan = Plan.new(plan_params)
      if @plan.save
        AuditLog.create!(
          actor_type: "PlatformAdmin",
          actor_id: Current.platform_admin.id,
          action: "admin.plan_created",
          target_type: "Plan",
          target_id: @plan.id,
          created_at: Time.current
        )
        redirect_to admin_plans_path, notice: "Plan '#{@plan.name}' created."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
      @plan = Plan.find(params[:id])
    end

    def update
      @plan = Plan.find(params[:id])
      if @plan.update(plan_params)
        AuditLog.create!(
          actor_type: "PlatformAdmin",
          actor_id: Current.platform_admin.id,
          action: "admin.plan_updated",
          target_type: "Plan",
          target_id: @plan.id,
          created_at: Time.current
        )
        redirect_to admin_plans_path, notice: "Plan '#{@plan.name}' updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def toggle_active
      @plan = Plan.find(params[:id])
      @plan.update!(active: !@plan.active?)
      redirect_to admin_plans_path, notice: "Plan '#{@plan.name}' updated."
    end

    private

    def plan_params
      params.require(:plan).permit(
        :name, :slug, :tagline, :price_monthly_inr,
        :max_agents, :max_monthly_conversations,
        :ai_bot_enabled, :data_tools_enabled, :email_threading_enabled,
        :popular, :position, :active
      )
    end
  end
end
