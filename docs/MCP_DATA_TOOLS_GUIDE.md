# MCP & Support Data Tools Integration Guide (Multi-App)

SupportAgent lets **any registered application** expose live, read-only data to the AI support assistant without ever sharing database credentials or letting the AI write SQL or URLs.

Two protocols are supported out of the box—every app picks whichever fits best:
- **`rest_v1`**: Simple `GET /tools` + `POST /tools/:name` endpoints (fastest to add in Rails/Express/Django).
- **`mcp_http`**: Standard **Model Context Protocol (MCP)** JSON-RPC 2.0 over HTTP (`tools/list` + `tools/call`).

---

## 1. Access Levels (Two-Tier Security Model)

| `access_level` | Who can trigger it | JWT `sub` claim | Examples |
| --- | --- | --- | --- |
| **`user_verified`** *(default)* | Verified logged-in users only | `contact.external_user_id` from verified session | `get_account_status`, `get_my_orders`, `get_my_listings` |
| **`public_catalog`** *(admin opt-in)* | Anyone in the widget (including guests) | `"public_catalog"` (no user ID, no PII) | `count_properties_by_city`, `get_pricing_plans`, `get_store_hours` |

**Security rules enforced automatically:**
- ES256 signed JWT (`60s` expiry, `iss: "support-system"`, `aud: app.slug`, single-use `jti`, `scope: tool.name`).
- Every argument is validated against the tool's `input_schema` (unknown keys and caller-supplied `user_id` on `user_verified` tools are stripped).
- Only fields listed in `allowed_fields` survive response filtering before the AI ever sees them.
- All discovered tools start **`active: false`** (pending Admin approval).
- Rate-limited and audit-logged (`data_tool.called` / `data_tool.tested`).
- HTTPS required in production (`localhost` / `127.0.0.1` allowed in local development).

---

## 2. REST v1 Contract

### Discovery (`GET {base_url}/tools`) — Optional
```json
{
  "tools": [
    {
      "name": "count_properties_by_city",
      "description": "Get live count of available properties in a city",
      "access_level": "public_catalog",
      "input_schema": {
        "type": "object",
        "properties": {
          "city": { "type": "string", "description": "City name e.g. Rewa or Satna" }
        },
        "required": ["city"]
      },
      "allowed_fields": ["city", "count", "available_for_rent", "available_for_sale"]
    }
  ]
}
```

### Tool Call (`POST {base_url}/tools/:name`)
Header: `Authorization: Bearer <ES256 JWT>`

Request:
```json
{ "params": { "city": "Satna" } }
```

Success Response:
```json
{
  "ok": true,
  "data": {
    "city": "Satna",
    "count": 14,
    "available_for_rent": 6,
    "available_for_sale": 8
  }
}
```

Error Response:
```json
{ "ok": false, "error": "NOT_FOUND" }
```

---

## 3. MCP JSON-RPC 2.0 over HTTP (`mcp_http`)

Single endpoint: `POST {base_url}` with `Authorization: Bearer <ES256 JWT>`.

### Discovery (`tools/list`)
```json
{ "jsonrpc": "2.0", "id": "1", "method": "tools/list", "params": {} }
```
Response:
```json
{
  "jsonrpc": "2.0",
  "id": "1",
  "result": {
    "tools": [
      {
        "name": "count_properties_by_city",
        "description": "Get live count of available properties in a city",
        "inputSchema": {
          "type": "object",
          "properties": { "city": { "type": "string" } },
          "required": ["city"]
        },
        "allowed_fields": ["city", "count", "available_for_rent", "available_for_sale"]
      }
    ]
  }
}
```

### Tool Call (`tools/call`)
```json
{
  "jsonrpc": "2.0",
  "id": "2",
  "method": "tools/call",
  "params": {
    "name": "count_properties_by_city",
    "arguments": { "city": "Rewa" }
  }
}
```
Response (`structuredContent` or JSON inside `content[0].text`):
```json
{
  "jsonrpc": "2.0",
  "id": "2",
  "result": {
    "structuredContent": {
      "city": "Rewa",
      "count": 21,
      "available_for_rent": 9,
      "available_for_sale": 12
    }
  }
}
```

---

## 4. Copy-Paste Rails Example (Ready for VindhyaSpaces on Port `3001`)

Add routes in your app (`config/routes.rb`):
```ruby
namespace :support do
  namespace :v1 do
    get  "tools", to: "tools#index"
    post "tools/:name", to: "tools#create"
  end
end
```

Create `app/controllers/support/v1/tools_controller.rb`:
```ruby
class Support::V1::ToolsController < ActionController::API
  # Copy from Admin -> Apps -> Configure -> "Data API ES256 Signing Key"
  # (NOT the "Widget Signing Public Key" — they are two separate keypairs).
  PUBLIC_KEY = OpenSSL::PKey.read(ENV.fetch("SUPPORT_DATA_API_PUBLIC_KEY").gsub('\n', "\n"))
  APP_SLUG   = ENV.fetch("SUPPORT_APP_SLUG", "vindhyaspaces")

  before_action :verify_support_jwt!

  def index
    return render_forbidden unless @claims["scope"] == "tools/list"

    render json: {
      tools: [
        {
          name: "count_properties_by_city",
          description: "Live count of available properties in a city (Rewa, Satna, Sidhi, Singrauli, etc.)",
          access_level: "public_catalog",
          input_schema: {
            type: "object",
            properties: {
              city: { type: "string", description: "City name" }
            },
            required: ["city"]
          },
          allowed_fields: %w[city count available_for_rent available_for_sale]
        }
      ]
    }
  end

  def create
    tool_name = params[:name].to_s
    return render_forbidden unless @claims["scope"] == tool_name

    tool_params = params[:params].is_a?(ActionController::Parameters) ? params[:params] : {}

    case tool_name
    when "count_properties_by_city"
      city = tool_params[:city].to_s.strip
      return render json: { ok: false, error: "INVALID_CITY" }, status: :unprocessable_entity if city.blank?

      # Replace with your app's read-only scope / column names:
      scope = Property.where(status: "active").where("LOWER(city) = ?", city.downcase)
      render json: {
        ok: true,
        data: {
          city: city,
          count: scope.count,
          available_for_rent: scope.where(listing_type: "rent").count,
          available_for_sale: scope.where(listing_type: "sale").count
        }
      }
    when "get_account_status"
      return render_forbidden if @claims["sub"] == "public_catalog"

      user = User.find_by(id: @claims["sub"])
      return render json: { ok: false, error: "NOT_FOUND" }, status: :not_found unless user

      render json: { ok: true, data: { status: user.status, reason_code: user.try(:status_reason), since: user.updated_at.iso8601 } }
    else
      render json: { ok: false, error: "NOT_FOUND" }, status: :not_found
    end
  end

  private

  def verify_support_jwt!
    token = request.authorization.to_s.delete_prefix("Bearer ").strip
    if token.blank?
      Rails.logger.warn("[SupportJWT] Missing Bearer Authorization header")
      return render_forbidden
    end

    @claims, = JWT.decode(
      token,
      PUBLIC_KEY,
      true,
      algorithms: ["ES256"],
      iss: "support-system",
      verify_iss: true,
      aud: APP_SLUG,
      verify_aud: true,
      required_claims: %w[exp sub jti scope]
    )

    unless Rails.cache.write("support_jti:#{@claims['jti']}", 1, unless_exist: true, expires_in: 2.minutes)
      Rails.logger.warn("[SupportJWT] jti replay rejected for #{@claims['scope']}")
      render_forbidden
    end
  rescue JWT::DecodeError, OpenSSL::PKey::PKeyError => e
    Rails.logger.warn("[SupportJWT] #{e.class}: #{e.message}")
    render_forbidden
  end

  def render_forbidden
    render json: { ok: false, error: "FORBIDDEN" }, status: :forbidden
  end
end
```

---

## 5. Connecting Any New App in SupportAgent Admin
1. Open **Admin → Apps → Configure** for your app.
2. Copy the **Data API ES256 Public Key** into your app's `SUPPORT_DATA_API_PUBLIC_KEY` env var.
3. Set **Support Data API Base URL** (e.g., `http://localhost:3001/support/v1` in dev, `https://api.yourapp.com/support/v1` in prod).
4. Click **Discover Tools** (or add a tool manually).
5. Review `allowed_fields`, set `access_level` (`user_verified` or `public_catalog`), click **Test Tool** with sample JSON like `{"city": "Satna"}`.
6. Click **Approve & Enable**—the AI bot can now answer live questions immediately!
