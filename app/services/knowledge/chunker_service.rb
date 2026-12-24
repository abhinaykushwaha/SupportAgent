module Knowledge
  class ChunkerService
    DEFAULT_MAX_CHARS = 800

    def initialize(max_chars: DEFAULT_MAX_CHARS)
      @max_chars = max_chars
    end

    def call(article)
      text = "#{article.title}\n\n#{article.body}".strip
      return [] if text.blank?

      paragraphs = text.split(/\n{2,}/)
      chunks = []
      current = +""

      paragraphs.each do |para|
        para = para.strip
        next if para.blank?

        if current.length + para.length + 2 <= @max_chars
          current << (current.empty? ? para : "\n\n#{para}")
        else
          chunks << current unless current.empty?
          current = para.length > @max_chars ? para[0, @max_chars] : para.dup
        end
      end

      chunks << current unless current.empty?
      chunks
    end
  end
end
