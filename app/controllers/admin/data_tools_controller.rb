module Admin
  class DataToolsController < ApplicationController
    def create
      @app = App.find(params[:app_id])
      fields = params[:allowed_fields].to_s.split(",").map(&:strip).reject(&:blank?)

      tool = @app.data_tools.build(
        name: params[:name].to_s.strip,
        description: params[:description].to_s.strip,
        allowed_fields: fields,
        active: true
      )
      authorize tool

      if tool.save
        redirect_to edit_admin_app_path(@app), notice: "Data tool '#{tool.name}' registered."
      else
        redirect_to edit_admin_app_path(@app), alert: tool.errors.full_messages.to_sentence
      end
    end

    def destroy
      @app = App.find(params[:app_id])
      tool = @app.data_tools.find(params[:id])
      authorize tool
      tool.destroy!
      redirect_to edit_admin_app_path(@app), notice: "Data tool removed."
    end
  end
end
