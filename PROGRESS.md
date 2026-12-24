# Build Progress

## Phase 0: Decisions — DONE
- Saved project decisions in [docs/decisions.md](docs/decisions.md).

## Phase 1–6 — DONE (CI Verified)
- Foundation, Login/2FA/ES256, Realtime Messaging, Widget, Agent Inbox, Help Center + Knowledge Search.

## Phase 7: AI Bot and Handoff — DONE (Pending CI Verification)
- Added `Ai::Redactor`, `Ai::Provider::OpenaiCompatible` (Groq `https://api.groq.com/openai/v1/chat/completions`, `openai/gpt-oss-120b`, `openai/gpt-oss-safeguard-20b`), `AI_ENABLED` off switch, and timeouts/rate-limit handling.
- Added `Ai::Safety::KeywordDetector` (English, Hindi, Gujarati, Hinglish) and `Ai::Safety::SafeguardClassifier`.
- Added `Ai::ReplyService` and `Ai::BotResponderJob` (grounded only in published articles, helplines for self-harm, silent after handoff).
- Added redaction, multilingual handoff, and 50-question evaluation tests.
