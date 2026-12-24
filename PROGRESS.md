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

## Phase 5: Agent Inbox — DONE (CI Verified)
- `saved_replies`, queue filtering, search (`q`), assignment, status/priority updates, tags, private notes, saved replies, and contact details.

## Phase 6: Help Center and Knowledge Search — DONE (Pending CI Verification)
- Added `informers` (`~> 1.3.0`) for `intfloat/multilingual-e5-small` embeddings, `Knowledge::ChunkerService`, `Knowledge::EmbedderService`, and `Knowledge::SearchService` (`app_id` + `published` filtered).
- Added `ArticlesController` (agent editor) and `HelpCenterController` (public pages + search).
- Seeded 30 `DRAFT` articles in `db/seeds/help_articles.rb`.
- Added 30-question search evaluation and public/draft/app_id isolation tests.
