# Build Progress

## Phase 0: Decisions — DONE
- Saved project decisions in [docs/decisions.md](docs/decisions.md).

## Phase 1: Foundation — SCAFFOLDED (Awaiting Local/CI Runtime Verification)
- Initialized Git repository, `.gitignore`, `.env.example`, `.ruby-version` (`4.0.10`), and `Gemfile` with pinned Rails `8.1.4.1` and dependencies.
- Created `compose.yaml` (`pgvector/pgvector:pg17` bound to `127.0.0.1:5432` + Rails `web` service), `Dockerfile.dev`, `Dockerfile`, and `config/deploy.yml` (Kamal).
- Added 9 database migrations (`apps`, `agents`, `app_memberships`, `contacts`, `conversations`, `messages`, `tags`, `conversation_tags`, `notes`, `articles`, `chunks` with `vector(384)`, `audit_logs`) with `app_id` isolation.
- Added ActiveRecord models, `config/initializers/filter_parameter_logging.rb`, `config/initializers/content_security_policy.rb`, Minitest suite, and `.github/workflows/ci.yml` (Minitest, Brakeman, `bundler-audit`).
- **Pending check:** Run `docker compose up --build` and `bin/ci` (requires Docker / Ruby 4.0.10) to verify migrations and tests pass.
