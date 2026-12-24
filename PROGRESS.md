# Build Progress

## Phase 0: Decisions — DONE
- Saved project decisions in [docs/decisions.md](docs/decisions.md).

## Phase 1: Foundation — DONE (Pending CI Verification)
- Configured Docker Compose (`pgvector/pgvector:pg17` + Rails 8.1 / Ruby 4.0.10), schema migrations with `app_id` isolation, ActiveRecord models, `Rakefile`, `config.ru`, Minitest suite, and GitHub Actions CI.

## Phase 2: Login and Permissions — DONE (Pending CI Verification)
- Added `AgentSession`, `AgentInvite`, `WidgetSession`, `Authentication`, `WidgetAuthentication`, `rotp` TOTP 2FA, Pundit policies, and `WidgetAuth::VerifyTokenService` (ES256 `ruby-jwt`).

## Phase 3: Realtime Messaging — DONE (Pending CI Verification)
- Added `Messages::CreateService` (saved before broadcast, `client_message_id` idempotency, ordering).
- Added `Api::V1::MessagesController` (`index` with `after_id` catch-up, `create` with rate limiting) and `MessagesController` (agent inbox replies with Pundit authorization).
- Added `ApplicationCable::Connection` (agent + widget token auth) and `ConversationChannel` (`catch_up`, `typing`, `mark_read`).
- Added Minitest & `ActionCable::Channel::TestCase` tests for retries, disconnects/catch-up, cross-app rejection, and two-agent replies.
