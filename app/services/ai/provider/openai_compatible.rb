require "net/http"
require "json"

module Ai
  module Provider
    class OpenaiCompatible
      DEFAULT_BASE_URL = "https://api.groq.com/openai/v1".freeze
      DEFAULT_TIMEOUT = 10

      class ProviderError < StandardError; end
      class RateLimitError < ProviderError; end

      def initialize(
        base_url: ENV.fetch("AI_BASE_URL", DEFAULT_BASE_URL),
        api_key: ENV["GROQ_API_KEY"],
        timeout: DEFAULT_TIMEOUT
      )
        @base_url = base_url.chomp("/")
        @api_key = api_key
        @timeout = timeout
      end

      def chat_completion(model:, messages:, temperature: 0.2, max_tokens: 500, response_format: nil)
        payload = {
          model: model,
          messages: messages,
          temperature: temperature,
          max_tokens: max_tokens
        }
        payload[:response_format] = response_format if response_format.present?

        parsed = perform_chat_request!(payload)
        content = parsed.dig("choices", 0, "message", "content")
        raise ProviderError, "Empty completion content" if content.blank?

        content
      end

      # OpenAI/Groq-compatible tool-calling completion.
      # Sends parallel_tool_calls: false for Groq models (e.g. openai/gpt-oss-120b)
      # that execute tool calls sequentially.
      def chat_completion_with_tools(model:, messages:, tools: [], tool_choice: "auto", temperature: 0.2, max_tokens: 1000)
        payload = {
          model: model,
          messages: messages,
          temperature: temperature,
          max_tokens: max_tokens
        }
        if tools.present?
          payload[:tools] = tools
          payload[:tool_choice] = tool_choice
          payload[:parallel_tool_calls] = false
        end

        parsed = perform_chat_request!(payload)
        message = parsed.dig("choices", 0, "message")
        raise ProviderError, "Empty completion message" unless message.is_a?(Hash)

        tool_calls = Array(message["tool_calls"])
        content = message["content"]
        raise ProviderError, "Empty completion content" if content.blank? && tool_calls.empty?

        {
          content: content.to_s,
          tool_calls: tool_calls,
          raw_message: message.slice("role", "content", "tool_calls").compact
        }
      end

      private

      def perform_chat_request!(payload)
        raise ProviderError, "AI is disabled" unless ENV.fetch("AI_ENABLED", "true") == "true"
        raise ProviderError, "Missing API key" if @api_key.blank?

        uri = URI.parse("#{@base_url}/chat/completions")
        http = Net::HTTP.new(uri.host, uri.port)
        http.use_ssl = (uri.scheme == "https")
        http.open_timeout = @timeout
        http.read_timeout = @timeout

        req = Net::HTTP::Post.new(uri.request_uri)
        req["Content-Type"] = "application/json"
        req["Authorization"] = "Bearer #{@api_key}"
        req.body = JSON.generate(payload)

        res = http.request(req)
        raise RateLimitError, "Rate limited by provider" if res.code.to_i == 429
        unless res.is_a?(Net::HTTPSuccess)
          Rails.logger.warn("[Ai::Provider::OpenaiCompatible] HTTP #{res.code}: #{res.body.to_s.truncate(300)}") if defined?(Rails)
          raise ProviderError, "Provider HTTP #{res.code}"
        end

        JSON.parse(res.body)
      rescue Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED => e
        raise ProviderError, "Provider network/timeout error: #{e.message}"
      rescue JSON::ParserError => e
        raise ProviderError, "Invalid provider JSON: #{e.message}"
      end
    end
  end
end
