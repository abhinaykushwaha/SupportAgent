module Paginatable
  extend ActiveSupport::Concern

  private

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
end
