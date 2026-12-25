module Admin
  class PlansController < Admin::BaseController
    def index
      @plans = Plan.catalog(include_inactive: true)
    end

    def create
      @plan = Plan.new(plan_params)
      if @plan.save
        redirect_to admin_plans_path, notice: "Plan '#{@plan.name}' created."
      else
        redirect_to admin_plans_path, alert: @plan.errors.full_messages.to_sentence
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
