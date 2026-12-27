class HomeController < ApplicationController
  skip_before_action :require_authenticated_agent

  def index
    @apps_count = App.approved.count
    @served_apps = App.approved.order(:id).limit(6)
    @published_articles_count = Article.published.count
    @plans = Plan.catalog
    resolve_active_campaign(app: nil)
  end
end
