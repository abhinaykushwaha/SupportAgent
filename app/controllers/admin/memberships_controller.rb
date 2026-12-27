module Admin
  class MembershipsController < Admin::BaseController
    def create
      @app = App.find_param!(params[:app_id])
      agent = @app.agents.find_by(id: params[:agent_id])
      unless agent
        redirect_to edit_admin_app_path(@app), alert: "That agent belongs to another app and cannot be assigned to #{@app.name}."
        return
      end
      membership = AppMembership.find_or_initialize_by(app: @app, agent: agent)
      membership.role = params[:role].presence || "agent"
      membership.save!

      AuditLog.create!(
        app: @app,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: "admin.membership_added",
        target_type: "Agent",
        target_id: agent.id,
        created_at: Time.current
      )

      redirect_to edit_admin_app_path(@app), notice: "#{agent.name} assigned to #{@app.name}."
    end

    def destroy
      @app = App.find_param!(params[:app_id])
      membership = @app.app_memberships.find(params[:id])
      membership.destroy!

      AuditLog.create!(
        app: @app,
        actor_type: "PlatformAdmin",
        actor_id: Current.platform_admin.id,
        action: "admin.membership_removed",
        target_type: "Agent",
        target_id: membership.agent_id,
        created_at: Time.current
      )

      redirect_to edit_admin_app_path(@app), notice: "Agent removed from #{@app.name}."
    end
  end
end
