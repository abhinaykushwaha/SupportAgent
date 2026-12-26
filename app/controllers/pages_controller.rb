class PagesController < ApplicationController
  skip_before_action :require_authenticated_agent

  def privacy
  end

  def status
    @app = App.approved.find_by(slug: params[:app_slug].to_s) if params[:app_slug].present?
  end
end
