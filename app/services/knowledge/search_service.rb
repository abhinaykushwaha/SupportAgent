module Knowledge
  class SearchService
    def initialize(embedder: Knowledge::EmbedderService.new)
      @embedder = embedder
    end

    # Always filters by app_id and published status.
    def call(app_id:, query:, locale: nil, limit: 5)
      return [] if app_id.blank? || query.to_s.strip.blank?

      query_vec = @embedder.embed_query(query.to_s.strip)

      base_chunks = Chunk.joins(:article)
                         .where(app_id: app_id)
                         .where(articles: { app_id: app_id, status: "published" })
      base_chunks = base_chunks.where(articles: { locale: locale }) if locale.present?

      chunks = base_chunks.nearest_neighbors(:embedding, query_vec, distance: "cosine")
                          .limit(limit * 3)
                          .includes(:article)

      seen_article_ids = {}
      results = []
      chunks.each do |chunk|
        next if seen_article_ids[chunk.article_id]

        seen_article_ids[chunk.article_id] = true
        results << {
          article: chunk.article,
          chunk: chunk,
          distance: chunk.neighbor_distance
        }
        break if results.size >= limit
      end

      results
    end
  end
end
