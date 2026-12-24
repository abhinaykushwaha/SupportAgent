# Build Progress

## Phase 0–8 — DONE (CI Verified)
- Decisions, Foundation, Login/2FA/ES256, Realtime Messaging, Widget, Agent Inbox, Help Center + Knowledge Search, AI Bot + Safety Handoff, Read-Only App Data Tools, Email/Notifications/Reports.

## UI/UX Overhaul & Visual Craft Pass (Steps 1–7) — DONE (CI Verified)
- `docs/DESIGN.md`, Tailwind CSS 4.7.1, dual-surface layout ("Obsidian & Hairline" + "Warm Paper & Ink"), Auth, Widget, Inbox, Help Center, Admin & Reports.

## Phase 9: Security and Launch — DONE (Pending Final CI Verification)
- Added `Privacy::DeleteContactService` (app-scoped contact deletion) and `Retention::PurgeJob` (12-month resolved conversation purge).
- Added encrypted backup script (`bin/backup`) and production operations/incident runbook (`docs/RUNBOOK.md`).
- Added Minitest suite for retention, deletion, and `AI_ENABLED=false` emergency off-switch.
