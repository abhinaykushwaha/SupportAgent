# Build plan: custom support platform

## Version 1 features
- Chat widget: live messages, history, typing, read status, file upload, offline form.
- Agent inbox: queue, assign, status (bot, open, pending, resolved), priority, tags, private notes, saved replies, search, user details.
- Roles: admin and agent, with 2FA and an audit log.
- Help center: write, publish and search articles.
- AI bot with safe handoff. Email replies and notifications. Basic reports.
- Several apps in one system.
Later: WhatsApp and social channels, video calls, co-browsing, campaigns.

## Phase 0: Decisions
Ask me: app tech stack (web and mobile), domain, server, languages, team size, file storage, email provider.
Check: answers saved in docs/decisions.md.

## Phase 1: Foundation
Rails app, Docker Compose for Postgres, database schema and migrations (apps, agents, contacts, conversations, messages, tags, notes, articles, chunks, audit_log), CI.
Check: one command starts everything; migrations run on an empty database.
Every app is registered with its own `app_id`, branding, allowed domains, signing key, help articles, AI instructions and assigned agents.

## Phase 2: Login and permissions
Agent invite, login, 2FA, roles. App users are verified by a short-lived token signed by my app's backend.
Check: tests prove users and agents cannot reach other users' or apps' data.

## Phase 3: Realtime messaging
Message API and Action Cable channels, saved before delivery, no duplicates on retry, ordering, reconnect catch-up.
Check: tests for disconnects, retries and two agents at once.

## Phase 4: Widget
Loader script, iframe, mobile layout, WebView support, safe file uploads.
Check: full chat works on a sample page and on a phone.

## Phase 5: Agent inbox
All inbox features listed above, accessible and fast with 10,000 test conversations.
Check: browser tests for reply, assign, note, resolve and search.

## Phase 6: Help center and knowledge search
Article editor and public pages. Draft 30 articles marked DRAFT for me to correct. Embed published ones with `intfloat/multilingual-e5-small` (try the `informers` gem and confirm it works).
Check: search returns the right article for 30 test questions.

## Phase 7: AI bot and handoff
OpenAI-compatible provider interface, starting with Groq (`openai/gpt-oss-120b`). Redaction, timeouts, rate limit handling. Answer only from published articles, with a link.
Rules in code: self-harm, child safety and threats go to a human at once; hacked accounts, harassment and impersonation are high priority; appeals, verification, billing, lost email or phone, and requests for a person go to a human. Bot stays silent after handoff.
Check: 50-question evaluation including trick questions; a test for every handoff rule in each language.
Safety layers from the tech guide: keywords (English, Hindi, Gujarati, Hinglish), `openai/gpt-oss-safeguard-20b` classifier with a written policy, check of the bot's reply, user urgent button, agent priority override. Classifier errors go to a human. Show helplines on self-harm messages. Never send suspected child abuse images to any model.

## Phase 7B: Read-only app data tools
Follow docs/DB_READ_GUIDE_HINGLISH.md. Never connect to an app's database directly.
Build: admin-only app and tool registry, ES256 signed requests (60 seconds, single use), response field allowlist, audit log, rate limits, per-app signing keys, handoff when the app API fails.
Start with one tool, `get_account_status`, against a mock app API with fake data.
Check: tests for cross-user and cross-app access, expired and reused tokens, prompt injection, extra fields and API failure.

## Phase 8: Email, notifications, reports
Public help form with spam protection, inbound and outbound email threading, agent alerts, response and resolution times.
Check: an email reply lands in the correct conversation and a forged sender cannot read history.

## Phase 9: Security and launch
HTTPS, firewall, rate limits, encrypted backups, retention and deletion, monitoring, load test, AI off switch, runbook, rollback.
Check: restore a backup; report every security rule as pass or fail with evidence; I approve before a small first release.
Also complete the checklists in all three guides.
