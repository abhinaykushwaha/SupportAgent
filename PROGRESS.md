# Build Progress

## Phase 0–7 — DONE (CI Verified)
- Decisions, Foundation, Login/2FA/ES256, Realtime Messaging, Widget, Agent Inbox, Help Center + Knowledge Search, AI Bot + Safety Handoff.

## Phase 7B: Read-Only App Data Tools — DONE (Pending CI Verification)
- Added `data_tools` table and `apps.data_api_base_url` / per-app ES256 keypair columns (`20261224000013_create_data_tools_and_app_api_fields.rb`).
- Added `DataTool` model, admin-only `DataToolPolicy`, `Admin::AppsController`, and `Admin::DataToolsController`.
- Added `DataTools::ClientService` (verified `Contact` required, 60s single-use ES256 JWT, `allowed_fields` response filtering, per-user rate limit, `AuditLog`).
- Added security & contract tests against a mock app API (`get_account_status`).
