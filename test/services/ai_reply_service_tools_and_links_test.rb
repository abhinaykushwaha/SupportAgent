require "test_helper"

class AiReplyServiceToolsAndLinksTest < ActiveSupport::TestCase
  class ToolAwareMockProvider
    attr_reader :seen_tools_by_call

    def initialize(tool_calls_sequence: nil, fail_tool_call: false)
      @tool_calls_sequence = tool_calls_sequence
      @fail_tool_call = fail_tool_call
      @seen_tools_by_call = []
      @step = 0
    end

    def chat_completion(model:, messages:, **_opts)
      return { category: "how_to", severity: "safe", reason: "normal" }.to_json if model.include?("safeguard")

      "You can view available listings on the Properties page."
    end

    def chat_completion_with_tools(model:, messages:, tools: [], **_opts)
      @seen_tools_by_call << tools.map { |t| t.dig(:function, :name) }

      if @step == 0 && @tool_calls_sequence
        @step += 1
        return {
          content: "",
          tool_calls: @tool_calls_sequence,
          raw_message: { "role" => "assistant", "content" => nil, "tool_calls" => @tool_calls_sequence }
        }
      end

      tool_msg = messages.reverse.find { |m| m[:role] == "tool" }
      if tool_msg
        data = JSON.parse(tool_msg[:content])
        return {
          content: "There are currently #{data['count']} available properties in #{data['city']}.",
          tool_calls: [],
          raw_message: { "role" => "assistant", "content" => "ok" }
        }
      end

      {
        content: "Here is the answer without forcing a link.",
        tool_calls: [],
        raw_message: { "role" => "assistant", "content" => "ok" }
      }
    end
  end

  setup do
    ec = OpenSSL::PKey::EC.generate("prime256v1")
    @plan = Plan.find_or_create_by!(slug: "growth") do |p|
      p.name = "Growth"
      p.ai_bot_enabled = true
      p.data_tools_enabled = true
      p.max_agents = 10
      p.max_monthly_conversations = 5000
    end
    @support_app = App.create!(
      name: "VindhyaTest",
      slug: "vindhya-test",
      plan: @plan,
      data_api_base_url: "https://api.vindhyatest.example/support/v1",
      data_api_private_key_pem: ec.to_pem,
      data_api_public_key_pem: ec.public_to_pem
    )
    @public_tool = DataTool.create!(
      app: @support_app,
      name: "count_properties_by_city",
      description: "Live property count by city",
      access_level: "public_catalog",
      protocol: "rest_v1",
      input_schema: { "type" => "object", "properties" => { "city" => { "type" => "string" } }, "required" => [ "city" ] },
      allowed_fields: %w[city count],
      active: true
    )
    @private_tool = DataTool.create!(
      app: @support_app,
      name: "get_account_status",
      description: "User account status",
      access_level: "user_verified",
      protocol: "rest_v1",
      allowed_fields: %w[status],
      active: true
    )

    @embedder = Knowledge::EmbedderService.new(backend: "deterministic")
    @search = Knowledge::SearchService.new(embedder: @embedder)
    art = Article.create!(
      app: @support_app,
      locale: "en",
      slug: "browse-properties",
      title: "Browse Properties",
      body: "Use the Properties page to browse listings by city.",
      status: "published",
      published_at: Time.current
    )
    @embedder.index_article!(art)

    @guest = Contact.create!(app: @support_app, verified: false, locale: "en")
    @verified = Contact.create!(app: @support_app, external_user_id: "vs_u_42", verified: true, locale: "en")
  end

  test "replies warmly to OK and Thanks without appending any help article link" do
    provider = ToolAwareMockProvider.new
    service = Ai::ReplyService.new(provider: provider, search_service: @search)

    %w[OK thanks Hello!].each do |text|
      conv = Conversation.create!(app: @support_app, contact: @guest, status: "bot", priority: "normal", channel: "widget")
      Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @guest.id, body: text)

      assert_equal :replied, service.call(conv)
      bot_reply = conv.messages.where(sender_type: "bot").last.body
      refute_includes bot_reply, "/help/"
      refute_includes bot_reply, "Help article:"
    end
  end

  test "unverified guest can trigger public_catalog tool for Satna count and never sees user_verified tool" do
    mock_http = ->(body:, **_) { { "ok" => true, "data" => { "city" => body[:params]["city"], "count" => 14, "secret" => "hidden" } } }
    data_client = DataTools::ClientService.new(http_client: mock_http, cache: ActiveSupport::Cache::MemoryStore.new)
    provider = ToolAwareMockProvider.new(tool_calls_sequence: [
      { "id" => "tc_1", "type" => "function", "function" => { "name" => "count_properties_by_city", "arguments" => '{"city":"Satna"}' } }
    ])

    conv = Conversation.create!(app: @support_app, contact: @guest, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @guest.id, body: "How many properties in Satna?")

    service = Ai::ReplyService.new(provider: provider, search_service: @search, data_tools_client: data_client)
    assert_equal :replied, service.call(conv)

    bot_reply = conv.messages.where(sender_type: "bot").last.body
    assert_includes bot_reply, "14"
    assert_includes bot_reply, "Satna"
    refute_includes bot_reply, "Help article:"
    assert_equal [ "count_properties_by_city" ], provider.seen_tools_by_call.first
    refute_includes provider.seen_tools_by_call.first, "get_account_status"
  end

  test "verified user gets both public_catalog and user_verified tools" do
    provider = ToolAwareMockProvider.new
    conv = Conversation.create!(app: @support_app, contact: @verified, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @verified.id, body: "Check my listings and account")

    service = Ai::ReplyService.new(provider: provider, search_service: @search)
    assert_equal :replied, service.call(conv)

    assert_equal %w[count_properties_by_city get_account_status], provider.seen_tools_by_call.first.sort
  end

  test "does not force-append Help article link when model omits it" do
    provider = ToolAwareMockProvider.new
    conv = Conversation.create!(app: @support_app, contact: @guest, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @guest.id, body: "Where can I browse listings?")

    service = Ai::ReplyService.new(provider: provider, search_service: @search)
    assert_equal :replied, service.call(conv)
    refute_includes conv.messages.where(sender_type: "bot").last.body, "Help article:"
  end

  test "strips help article links when answer came from live data tool" do
    mock_http = ->(body:, **_) { { "ok" => true, "data" => { "city" => body[:params]["city"], "count" => 17 } } }
    data_client = DataTools::ClientService.new(http_client: mock_http, cache: ActiveSupport::Cache::MemoryStore.new)
    leaky_provider = Class.new(ToolAwareMockProvider) do
      def chat_completion_with_tools(model:, messages:, tools: [], **_opts)
        if messages.none? { |m| m[:role] == "tool" }
          return {
            content: "",
            tool_calls: [ { "id" => "tc_1", "type" => "function", "function" => { "name" => "count_properties_by_city", "arguments" => '{"city":"Rewa"}' } } ],
            raw_message: { "role" => "assistant", "content" => nil, "tool_calls" => [ { "id" => "tc_1", "type" => "function", "function" => { "name" => "count_properties_by_city", "arguments" => '{"city":"Rewa"}' } } ] }
          }
        end

        {
          content: "There are **17 plots** currently available in Rewa. For more details on checking property counts by city, you can visit our help article: /help/vindhya-test/browse-properties.",
          tool_calls: [],
          raw_message: { "role" => "assistant", "content" => "ok" }
        }
      end
    end.new

    conv = Conversation.create!(app: @support_app, contact: @guest, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @guest.id, body: "How many plots in rewa city?")

    service = Ai::ReplyService.new(provider: leaky_provider, search_service: @search, data_tools_client: data_client)
    assert_equal :replied, service.call(conv)

    bot_reply = conv.messages.where(sender_type: "bot").last.body
    assert_equal "There are **17 plots** currently available in Rewa.", bot_reply
    refute_includes bot_reply, "/help/"
  end

  test "keeps help article link when answer came from articles without tool call" do
    article_provider = Class.new(ToolAwareMockProvider) do
      def chat_completion_with_tools(model:, messages:, tools: [], **_opts)
        {
          content: "Browse listings on the Properties page. See /help/vindhya-test/browse-properties",
          tool_calls: [],
          raw_message: { "role" => "assistant", "content" => "ok" }
        }
      end
    end.new

    conv = Conversation.create!(app: @support_app, contact: @guest, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @guest.id, body: "How do I browse listings?")

    service = Ai::ReplyService.new(provider: article_provider, search_service: @search)
    assert_equal :replied, service.call(conv)

    bot_reply = conv.messages.where(sender_type: "bot").last.body
    assert_includes bot_reply, "/help/vindhya-test/browse-properties"
  end

  test "hands off to human if live data tool API fails" do
    failing_http = ->(**_) { raise StandardError, "Connection refused" }
    data_client = DataTools::ClientService.new(http_client: failing_http, cache: ActiveSupport::Cache::MemoryStore.new)
    provider = ToolAwareMockProvider.new(tool_calls_sequence: [
      { "id" => "tc_1", "type" => "function", "function" => { "name" => "count_properties_by_city", "arguments" => '{"city":"Rewa"}' } }
    ])

    conv = Conversation.create!(app: @support_app, contact: @guest, status: "bot", priority: "normal", channel: "widget")
    Message.create!(app: @support_app, conversation: conv, sender_type: "contact", sender_id: @guest.id, body: "How many properties in Rewa?")

    service = Ai::ReplyService.new(provider: provider, search_service: @search, data_tools_client: data_client)
    assert_equal :handed_off, service.call(conv)
    assert conv.reload.bot_muted?
    assert_equal "open", conv.status
  end
end
