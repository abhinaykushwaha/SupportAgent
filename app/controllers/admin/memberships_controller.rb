module Admin
  class MembershipsController < ApplicationController
    def create
      @app = App.find(params[:app_id])
      authorize @app, :update?

      agent = Agent.find(params[:agent_id])
      membership = AppMembership.find_or_initialize_by(app: @app, agent: agent)
      membership.role = params[:role].presence || "agent"
      membership.save!

      AuditLog.create!(
        app: @app,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "admin.membership_added",
        target_type: "Agent",
        target_id: agent.id,
        created_at: Time.current
      )

      redirect_to edit_admin_app_path(@app), notice: "#{agent.name} assigned to #{@app.name}."
    end

    def destroy
      @app = App.find(params[:app_id])
      authorize @app, :update?

      membership = @app.app_memberships.find(params[:id])
      membership.destroy!

      AuditLog.create!(
        app: @app,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "admin.membership_removed",
        target_type: "Agent",
        target_id: membership.agent_id,
        created_at: Time.current
      )

      redirect_to edit_admin_app_path(@app), notice: "Agent removed from #{@app.name}."
    end
  end
end
