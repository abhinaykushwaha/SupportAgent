class HomeController < ApplicationController
  skip_before_action :require_authenticated_agent

  def index
    @featured_app = App.where(active: true).order(:id).first
    @apps_count = App.where(active: true).count
    @published_articles_count = Article.published.count
  end
end
