require "digest"

module Knowledge
  class EmbedderService
    DIMENSIONS = 384
    DEFAULT_MODEL = "intfloat/multilingual-e5-small".freeze

    def self.pipeline
      @pipeline ||= begin
        require "informers"
        Informers.pipeline("embedding", ENV.fetch("EMBEDDING_MODEL", DEFAULT_MODEL))
      end
    end

    def initialize(backend: ENV.fetch("EMBEDDING_BACKEND", Rails.env.test? ? "deterministic" : "informers"))
      @backend = backend
    end

    def embed_passage(text)
      embed("passage: #{text}")
    end

    def embed_query(text)
      embed("query: #{text}")
    end

    def index_article!(article)
      return if article.status != "published"

      texts = Knowledge::ChunkerService.new.call(article)
      ActiveRecord::Base.transaction do
        article.chunks.delete_all
        texts.each_with_index do |chunk_text, idx|
          Chunk.create!(
            app_id: article.app_id,
            article: article,
            chunk_index: idx,
            content: chunk_text,
            embedding: embed_passage(chunk_text)
          )
        end
      end
    end

    private

    def embed(prefixed_text)
      if @backend == "informers"
        self.class.pipeline.call([ prefixed_text ]).first
      else
        deterministic_vector(prefixed_text)
      end
    end

    # Deterministic 384-dim bag-of-words hashed projection for offline/CI tests.
    def deterministic_vector(text)
      vec = Array.new(DIMENSIONS, 0.0)
      tokens = text.downcase.scan(/[a-z0-9\p{Devanagari}\p{Gujarati}]+/)
      tokens.each do |tok|
        idx = Digest::SHA256.hexdigest(tok).to_i(16) % DIMENSIONS
        vec[idx] += 1.0
      end
      norm = Math.sqrt(vec.sum { |v| v * v })
      norm.positive? ? vec.map { |v| v / norm } : vec
    end
  end
end
