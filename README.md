# SupportDesk — Custom Customer Support Platform

A custom Ruby on Rails 8.1 monolith (Ruby 4.0.10, PostgreSQL + `pgvector`, Hotwire, Solid Queue/Cable/Cache, Tailwind CSS) for multi-app customer support with an embeddable chat widget, agent inbox, knowledge base, safety-layered AI bot, read-only app data tools, and email threading.

---

## 1. Prerequisites
- **Option A (Recommended):** Docker & Docker Compose
- **Option B (Local):** Ruby `4.0.10`, PostgreSQL `17` with `pgvector` extension, `foreman`

---

## 2. Quick Start (Local Development)

1. **Configure environment variables:**
   ```bash
   cp .env.example .env
   ```
   Fill in `SECRET_KEY_BASE` (e.g. `openssl rand -hex 64`) and `POSTGRES_PASSWORD`. Never commit `.env`.

2. **Start with Docker Compose:**
   ```bash
   docker compose up --build
   ```
   Or locally with Rails 8 `bin/setup` / `bin/dev`:
   ```bash
   bin/setup
   bin/dev
   ```

3. **Seed sample app & 30 `DRAFT` help articles:**
   ```bash
   bundle exec rails db:seed
   ```
   This creates the `example-social` app and 30 draft articles (`db/seeds/help_articles.rb`) for you to review and publish.

4. **Create your first Admin agent:**
   ```bash
   bundle exec rails runner 'Agent.create!(name: "Admin", email: "admin@example.com", password: "change_this_strong_password", role: "admin")'
   ```
   Visit `http://localhost:3000/session/new`, sign in, and scan/enter the TOTP secret on the 2FA screen.

---

## 3. Core URLs & Surfaces
- **Agent Inbox:** `/conversations` (press `Cmd+K` / `Ctrl+K` to focus search)
- **Help Articles Editor:** `/articles`
- **Saved Replies:** `/saved_replies`
- **Reports:** `/reports`
- **Admin App & Data Tool Registry:** `/admin/apps` (admin-only)
- **Invite Agent:** `/invites/new` (admin-only)
- **Public Help Center:** `/help/:app_slug` (e.g. `/help/example-social`)
- **Public Locked-Out Support Form:** `/support/:app_slug` (e.g. `/support/example-social`)
- **Widget Sandbox Preview:** `/widget/sample?app=example-social` (non-production only)
- **Health Check:** `/up`

---

## 4. Embedding the Chat Widget in Your App

1. In `/admin/apps`, register your app's `slug`, `allowed_domains`, and **App Widget Public Key (ES256 PEM)**.
2. In your app's backend, sign a short-lived (5-minute) ES256 JWT for the logged-in user:
   ```ruby
   now = Time.current.to_i
   token = JWT.encode(
     { sub: current_user.id.to_s, app_id: "example-social", name: current_user.name, locale: "en", iat: now, exp: now + 300 },
     PRIVATE_EC_KEY,
     "ES256"
   )
   ```
3. Embed the loader script on your web page:
   ```html
   <script
     src="https://support.example-social.com/widget.js"
     data-app="example-social"
     data-host="https://support.example-social.com"
     data-token="<SHORT_LIVED_ES256_JWT>">
   </script>
   ```
4. **Mobile WebView:** Open `https://support.example-social.com/widget?app=example-social&webview=1#token=<SHORT_LIVED_ES256_JWT>`.

---

## 5. AI Bot, Safety & Read-Only App Data Tools
- **AI Bot (Groq):** Set `GROQ_API_KEY` in `.env` (uses `openai/gpt-oss-120b` + `openai/gpt-oss-safeguard-20b`). Set `AI_ENABLED=false` at any time to force all conversations straight to human agents.
- **Embeddings:** Published articles are chunked and embedded via `informers` (`intfloat/multilingual-e5-small`). Set `EMBEDDING_BACKEND=deterministic` in offline/test environments.
- **Read-Only Data Tools:** In `/admin/apps/:id/edit`, generate an ES256 keypair, share the public key with your app team, set `data_api_base_url`, and register tools (e.g. `get_account_status` with allowlisted fields). See [docs/DB_READ_GUIDE_HINGLISH.md](docs/DB_READ_GUIDE_HINGLISH.md).

---

## 6. Email, Backups, Retention & CI
- **Email (Brevo):** Configure `SMTP_*`, `MAILER_FROM`, and `INBOUND_EMAIL_WEBHOOK_SECRET` in `.env`. Inbound replies hit `POST /api/v1/inbound_emails` with `X-Webhook-Signature` (HMAC-SHA256).
- **Encrypted Backup:** `./bin/backup` (requires `DATABASE_URL` and `BACKUP_ENCRYPTION_KEY`).
- **Retention & User Deletion:** `Retention::PurgeJob.perform_later` and `Privacy::DeleteContactService`.
- **Operations Runbook:** See [docs/RUNBOOK.md](docs/RUNBOOK.md).
- **CI Checks:** Run `./bin/ci` (Minitest + Capybara, Brakeman, `bundler-audit`).
