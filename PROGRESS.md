# Build Progress

## Phase 0: Decisions — DONE
- Saved project decisions in [docs/decisions.md](docs/decisions.md).

## Phase 1: Foundation — SCAFFOLDED (Committed, Pending Local/CI Runtime Verification)
- Initialized Git repository, pushed `main` to `git@github.com:abhinaykushwaha/SupportAgent.git`.
- Configured Docker Compose (`pgvector/pgvector:pg17` + Rails 8.1 / Ruby 4.0.10), schema migrations with `app_id` isolation, ActiveRecord models, Minitest suite, and GitHub Actions CI.

## Phase 2: Login and Permissions — SCAFFOLDED (Pending Local/CI Runtime Verification)
- Added `AgentSession`, `AgentInvite`, and `WidgetSession` models + migration (`20261224000010_create_agent_sessions_and_invites.rb`).
- Implemented session authentication, admin-only invites, mandatory TOTP 2FA (`rotp`), and `rate_limit` throttling.
- Added Pundit policies (`ApplicationPolicy`, `AppPolicy`, `AgentInvitePolicy`, `ConversationPolicy`, `ContactPolicy`, `ArticlePolicy`, `NotePolicy`, `TagPolicy`) enforcing `app_id` and role isolation.
- Added `WidgetAuth::VerifyTokenService` (ES256 `ruby-jwt`, max 10-minute lifetime, `app_id` validation) and `Api::V1::WidgetSessionsController`.
- Added Minitest unit & integration tests for cross-app isolation, 2FA enforcement, and ES256 token validation.
