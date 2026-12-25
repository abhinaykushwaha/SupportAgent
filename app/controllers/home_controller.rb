class HomeController < ApplicationController
  skip_before_action :require_authenticated_agent

  def index
    @featured_app = App.approved.order(:id).first
    @apps_count = App.approved.count
    @published_articles_count = Article.published.count
    @plans = Plan.catalog
  end
end
