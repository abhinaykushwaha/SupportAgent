class ApplicationController < ActionController::Base
  include Authentication
  include Pundit::Authorization

  allow_browser versions: :modern

  rescue_from Pundit::NotAuthorizedError, with: :handle_unauthorized

  private

  def pundit_user
    current_agent
  end

  def paginate(scope, per_page: 25)
    page = [ params[:page].to_i, 1 ].max
    total_count = scope.except(:offset, :limit, :order).count
    total_count = total_count.size if total_count.is_a?(Hash)
    total_pages = [ (total_count.to_f / per_page).ceil, 1 ].max
    page = [ page, total_pages ].min

    records = scope.limit(per_page).offset((page - 1) * per_page)
    pagination = {
      page: page,
      per_page: per_page,
      total_count: total_count,
      total_pages: total_pages,
      has_prev: page > 1,
      has_next: page < total_pages
    }
    [ records, pagination ]
  end

  def handle_unauthorized
    respond_to do |format|
      format.html { redirect_to root_path, alert: "You are not authorized to perform this action." }
      format.json { render json: { error: "Forbidden" }, status: :forbidden }
    end
  end
end
