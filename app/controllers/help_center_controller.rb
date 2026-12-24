class HelpCenterController < ApplicationController
  skip_before_action :require_authenticated_agent
  before_action :load_app

  def index
    scope = @app.articles.published
    scope = scope.where(locale: params[:locale]) if params[:locale].present?

    if params[:q].present?
      results = Knowledge::SearchService.new.call(
        app_id: @app.id,
        query: params[:q],
        locale: params[:locale].presence,
        limit: 10
      )
      @articles = results.map { |r| r[:article] }
    else
      @articles = scope.order(:title)
    end
  end

  def show
    scope = @app.articles.published
    @article = if params[:locale].present?
      scope.find_by!(slug: params[:slug], locale: params[:locale])
    else
      scope.find_by!(slug: params[:slug])
    end
  rescue ActiveRecord::RecordNotFound
    render plain: "Article not found", status: :not_found
  end

  private

  def load_app
    @app = App.find_by(slug: params[:app_slug].to_s, active: true)
    render plain: "Help center not found", status: :not_found if @app.nil?
  end
end
