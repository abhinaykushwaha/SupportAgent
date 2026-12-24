# Project Decisions (Phase 0)

Selected defaults aligned with `AGENTS.md`, `PLAN.md`, and `docs/TECH_COST_SAFETY_GUIDE_HINGLISH.md`. Replace placeholder domains and provider credentials in `.env` before production launch.

## 1. App Tech Stack (Web & Mobile)
- **Support Platform:** Ruby on Rails 8.1 monolith (Ruby 4.0) with Hotwire (Turbo + Stimulus), Solid Cable, Solid Queue, Solid Cache, PostgreSQL + `pgvector` (`neighbor`).
- **Client Apps (X-like social apps):**
  - **Web:** Any modern web app (e.g., Next.js / React / Rails) embedding the lightweight JS loader (`widget.js`) + Rails-served `<iframe>`.
  - **Mobile:** React Native / Flutter / native iOS & Android embedding the widget via WebView.
  - **Auth handoff:** Client app backend signs a short-lived (5-minute) ES256 JWT (`ruby-jwt`) using the app's private key; the support platform verifies with the app's registered public key (`app_id`). No third-party cookies.

## 2. Domain
- **Support platform:** `support.example-social.com` (configured via `APP_HOST` in `.env`).
- **Allowed embedding origins (per `app_id`):** `https://example-social.com`, `https://app.example-social.com`, and `http://localhost:*` in development/test. Enforced via `Content-Security-Policy: frame-ancestors`.

## 3. Server & Hosting
- **Development:** Docker Compose for PostgreSQL (`pgvector/pgvector:pg17`), running Rails locally (or in container).
- **Production:** Linux VPS (e.g., Hetzner / DigitalOcean) deployed with **Kamal** + **Caddy** (automatic HTTPS) behind Cloudflare. PostgreSQL bound strictly to private/Docker network (never exposed to the public internet).

## 4. Languages
- **Launch languages:** English (`en`), Hindi (`hi`), Gujarati (`gu`), and Hinglish (`hi-Latn`).
- Help center articles, safety keyword lists, AI bot prompts, and handoff/helpline responses support all four.

## 5. Team Size
- **Initial launch:** 1–2 Admins, 3–5 Support Agents.
- Enforced via Pundit roles (`admin`, `agent`) with mandatory TOTP 2FA and audit logging.

## 6. File Storage
- **Development / Test:** Active Storage `:local` / `:test` disk service.
- **Production:** **Cloudflare R2** (S3-compatible, private bucket, short-lived signed download URLs after permission checks, 10 GB/month free tier).

## 7. Email Provider
- **Provider:** **Brevo** (300 emails/day free tier) via SMTP for outbound Action Mailer and webhook/inbound parse for Action Mailbox, with `.env`-configurable credentials so switching to Postmark/SES/Resend requires no code changes.
