# Build Progress

## Phase 0–7B — DONE (CI Verified)
- Decisions, Foundation, Login/2FA/ES256, Realtime Messaging, Widget, Agent Inbox, Help Center + Knowledge Search, AI Bot + Safety Handoff, Read-Only App Data Tools.

## Phase 8: Email, Notifications, and Reports — DONE (Pending CI Verification)
- Added `email_thread_token` and `first_response_at` (`20261224000014_add_email_threading_and_response_times.rb`).
- Added `PublicHelpController` (honeypot + `rate_limit`, unverified contact creation), `ConversationMailer` (`ticket_confirmation`, `agent_reply`, `handoff_alert`), `Api::V1::InboundEmailsController` (HMAC-SHA256 + sender-match verification), and `ReportsController`.
- Added integration tests for public help form, inbound/outbound email threading, forged-sender rejection, and reports.
