# Production Security, Operations & Launch Runbook

## 1. Network, HTTPS & Firewall
- **TLS / HTTPS:** Kamal + Caddy (`config/deploy.yml`) terminates TLS automatically behind Cloudflare (`force_ssl = true` in `config/environments/production.rb`).
- **Firewall (UFW):** Allow only `22/tcp` (SSH key-only), `80/tcp`, and `443/tcp`. PostgreSQL (`5432`) is bound strictly to `127.0.0.1:5432` / Docker private network and **never** exposed publicly.

## 2. Encrypted Backups & Restore Drill
- **Create encrypted backup:**
  ```bash
  export BACKUP_ENCRYPTION_KEY="<secret-from-manager>"
  ./bin/backup
  ```
- **Verify restore into a scratch database:**
  ```bash
  openssl enc -d -aes-256-cbc -pbkdf2 -pass env:BACKUP_ENCRYPTION_KEY -in support_agent_<ts>.sql.gz.enc | gunzip | psql "$SCRATCH_DATABASE_URL"
  ```

## 3. AI Emergency Off-Switch
To disable all LLM calls immediately (forcing all bot conversations to hand off to human agents):
```bash
kamal env push   # with AI_ENABLED=false
kamal app restart
```

## 4. Rollback
```bash
kamal rollback <previous-git-sha>
```

## 5. Monitoring & Retention
- **Health endpoint:** `GET /up` (monitored by Uptime Kuma).
- **Retention job:** Schedule `Retention::PurgeJob.perform_later` daily to purge `resolved` conversations older than `RETENTION_MONTHS` (default `12`).
- **User deletion:** Run `Privacy::DeleteContactService.new.call(app_id: ..., contact_id: ...)` for DPDP/GDPR deletion requests.

## 6. Incident Response (CERT-In 6-Hour Window)
1. Revoke compromised keys/sessions (`AgentSession.delete_all`, rotate `SECRET_KEY_BASE` & app ES256 keys via `rotate_signing_key`).
2. Preserve `AuditLog` and server logs (without leaking PII).
3. Identify scope of affected `app_id` and `Contact` records.
4. Notify CERT-In within 6 hours (India) and affected users per DPDP Act.
5. Patch root cause and verify with CI before re-enabling traffic.
