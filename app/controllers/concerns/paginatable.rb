module Paginatable
  extend ActiveSupport::Concern

  private

  def paginate(scope, per_page: 25, per_page_options: nil)
    allowed_per_page = Array(per_page_options).map(&:to_i).select(&:positive?).uniq
    if allowed_per_page.any? && params[:per_page].present?
      requested = params[:per_page].to_i
      per_page = requested if allowed_per_page.include?(requested)
    end

    page = [ params[:page].to_i, 1 ].max
    total_count = scope.except(:offset, :limit, :order).count
    total_count = total_count.size if total_count.is_a?(Hash)
    total_pages = [ (total_count.to_f / per_page).ceil, 1 ].max
    page = [ page, total_pages ].min

    offset = (page - 1) * per_page
    records = scope.limit(per_page).offset(offset)
    from = total_count.zero? ? 0 : offset + 1
    to = total_count.zero? ? 0 : [ offset + per_page, total_count ].min

    pagination = {
      page: page,
      per_page: per_page,
      per_page_options: allowed_per_page.presence,
      from: from,
      to: to,
      total_count: total_count,
      total_pages: total_pages,
      has_prev: page > 1,
      has_next: page < total_pages
    }
    [ records, pagination ]
  end
end
