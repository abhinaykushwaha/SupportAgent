# Build Progress

## Phase 0: Decisions — DONE
- Saved project decisions in [docs/decisions.md](docs/decisions.md).

## Phase 1: Foundation — DONE (CI Verified)
- Docker Compose (`pgvector/pgvector:pg17` + Rails 8.1 / Ruby 4.0.10), schema migrations with `app_id` isolation, models, Minitest, and CI.

## Phase 2: Login and Permissions — DONE (CI Verified)
- `AgentSession`, `AgentInvite`, `WidgetSession`, `rotp` TOTP 2FA, Pundit policies, and ES256 `WidgetAuth::VerifyTokenService`.

## Phase 3: Realtime Messaging — DONE (CI Verified)
- `Messages::CreateService`, `Api::V1::MessagesController`, `MessagesController`, `ApplicationCable::Connection`, and `ConversationChannel`.

## Phase 4: Widget — DONE (CI Verified)
- `public/widget.js`, `WidgetController` with per-app `frame-ancestors` CSP, mobile/WebView layout, and safe Active Storage uploads (`Attachments::UploadService`).

## Phase 5: Agent Inbox — DONE (Pending CI Verification)
- Added `saved_replies` table + composite inbox index (`20261224000012_create_saved_replies_and_inbox_indexes.rb`).
- Implemented queue filtering, search (`q`), assignment, status/priority updates, tags, private notes, saved replies, and contact details sidebar.
- Added integration and Capybara system tests for reply, assign, note, tag, resolve, and search.
