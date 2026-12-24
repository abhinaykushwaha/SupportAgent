# Build Progress

## Phase 0: Decisions — DONE
- Saved project decisions in [docs/decisions.md](docs/decisions.md).

## Phase 1: Foundation — DONE (CI Verified)
- Configured Docker Compose (`pgvector/pgvector:pg17` + Rails 8.1 / Ruby 4.0.10), schema migrations with `app_id` isolation, ActiveRecord models, Minitest suite, and GitHub Actions CI.

## Phase 2: Login and Permissions — DONE (CI Verified)
- Added `AgentSession`, `AgentInvite`, `WidgetSession`, `Authentication`, `WidgetAuthentication`, `rotp` TOTP 2FA, Pundit policies, and `WidgetAuth::VerifyTokenService` (ES256 `ruby-jwt`).

## Phase 3: Realtime Messaging — DONE (CI Verified)
- Added `Messages::CreateService`, `Api::V1::MessagesController`, `MessagesController`, `ApplicationCable::Connection`, and `ConversationChannel` with idempotency and reconnect catch-up.

## Phase 4: Widget — DONE (Pending CI Verification)
- Added `public/widget.js` loader, `WidgetController` with per-app `Content-Security-Policy: frame-ancestors`, mobile/WebView responsive layout, and XSS-safe `widget_controller.js`.
- Added Active Storage tables (`20261224000011_create_active_storage_tables.rb`), `Attachments::UploadService` (MIME/size validation, UUID renaming), and `Api::V1::AttachmentsController` (permission-checked short-lived download URLs).
- Added controller and integration tests for CSP, WebView mode, XSS escaping, and attachment access control.
