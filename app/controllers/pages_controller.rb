class PagesController < ApplicationController
  skip_before_action :require_authenticated_agent

  def privacy
  end
end
