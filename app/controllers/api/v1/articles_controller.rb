module Api
  module V1
    class ArticlesController < ActionController::API
      rate_limit to: 60, within: 1.minute, only: :index, with: -> { render json: { error: "Rate limit exceeded" }, status: :too_many_requests }

      def index
        app = App.approved.find_by(slug: params[:app].to_s)
        return render json: { articles: [] }, status: :not_found if app.nil?

        query = params[:q].to_s.strip
        articles = if query.present?
          search_published_articles(app, query)
        else
          app.articles.published.order(updated_at: :desc).limit(10).to_a
        end

        render json: {
          articles: articles.map { |article| serialize_article(app, article) }
        }
      end

      private

      def search_published_articles(app, query)
        vector_results = begin
          Knowledge::SearchService.new.call(app_id: app.id, query: query, limit: 8).map { |r| r[:article] }
        rescue StandardError
          []
        end
        return vector_results if vector_results.any?

        term = "%#{ActiveRecord::Base.sanitize_sql_like(query)}%"
        app.articles.published
           .where("title ILIKE :q OR body ILIKE :q", q: term)
           .order(updated_at: :desc)
           .limit(8)
           .to_a
      end

      def serialize_article(app, article)
        plain_body = article.body.to_s.gsub(/[#*_`\[\]()]/, " ").squish
        {
          id: article.id,
          title: article.title,
          slug: article.slug,
          locale: article.locale,
          excerpt: plain_body.truncate(110),
          url: Rails.application.routes.url_helpers.help_article_path(app_slug: app.slug, slug: article.slug)
        }
      end
    end
  end
end
