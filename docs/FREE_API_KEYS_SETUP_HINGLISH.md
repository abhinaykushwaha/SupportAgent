# Free API Keys Setup Guide (Hinglish)

Is guide mein bataya gaya hai ki SupportDesk ke `.env` file mein saari **free-tier API keys** aur local secrets step-by-step kaise banayein aur add karein.

> **Important:** Pehle `.env.example` ko `.env` mein copy karein (`cp .env.example .env`). `.env` ko **kabhi git mein commit mat karein**.

---

## 1. Groq API Key (AI Bot + Safety Classifier) — **Free Tier**
Isse AI Bot (`openai/gpt-oss-120b`) aur Safety Classifier (`openai/gpt-oss-safeguard-20b`) chalte hain.

1. [console.groq.com](https://console.groq.com) par jaakar free account banayein / sign in karein.
2. Left menu mein **API Keys** → **Create API Key** par click karein.
3. Key ko name dein (e.g. `supportdesk-dev`) aur copy kar lein (`gsk_...`).
4. Apni `.env` file mein add karein:
   ```env
   AI_ENABLED=true
   GROQ_API_KEY=gsk_aapki_key_yahan
   GROQ_CHAT_MODEL=openai/gpt-oss-120b
   GROQ_SAFEGUARD_MODEL=openai/gpt-oss-safeguard-20b
   ```
5. **Note:** Agar `VindhyaSpaces` app par AI bot test karna hai, to `/admin/login` se login karke `VindhyaSpaces` ka plan **Growth** (ya **Scale**) par set karein, kyunki `Starter` plan par AI bot band rehta hai.

---

## 2. Brevo Email (SMTP + Inbound Webhook) — **Free Tier (300 emails/day)**
Isse locked-out user confirmation, agent alerts, aur email replies jaati hain.

1. [brevo.com](https://www.brevo.com) par free account banayein.
2. Top-right menu → **SMTP & API** → **SMTP** tab par jayein.
3. Wahan se apna **SMTP Login** (`SMTP_USERNAME`) aur **SMTP Key / Master Password** (`SMTP_PASSWORD`) copy karein.
4. Apna verified sender email `MAILER_FROM` mein daalein.
5. `.env` mein add karein:
   ```env
   SMTP_ADDRESS=smtp-relay.brevo.com
   SMTP_PORT=587
   SMTP_USERNAME=aapka_brevo_login
   SMTP_PASSWORD=aapki_brevo_smtp_key
   MAILER_FROM=support@yourdomain.com
   ```
6. **Inbound Email Webhook Secret:** Apne local terminal mein random secret banayein (`openssl rand -hex 32`) aur `.env` mein `INBOUND_EMAIL_WEBHOOK_SECRET=` par daalein.

---

## 3. Cloudflare R2 (File Uploads & Backups) — **Free Tier (10 GB/month)**
Local development mein `STORAGE_SERVICE=local` kaam karta hai, isliye R2 sirf production/staging ke liye zaroori hai.

1. [dash.cloudflare.com](https://dash.cloudflare.com) par sign in karein → **R2 Object Storage**.
2. **Create bucket** (e.g. `supportdesk-files`, private rakhein).
3. **Manage R2 API Tokens** → **Create API Token** (Object Read & Write permission sirf is bucket par).
4. `.env` mein add karein:
   ```env
   STORAGE_SERVICE=cloudflare_r2
   R2_ENDPOINT=https://<ACCOUNT_ID>.r2.cloudflarestorage.com
   R2_ACCESS_KEY_ID=aapki_access_key
   R2_SECRET_ACCESS_KEY=aapki_secret_key
   R2_BUCKET=supportdesk-files
   ```

---

## 4. Local Secrets (Bilkul Free — Terminal se Banayein)
Apne terminal (WSL/bash) mein yeh commands chalakar `.env` mein paste karein:

```bash
# 1. SECRET_KEY_BASE
openssl rand -hex 64

# 2. INBOUND_EMAIL_WEBHOOK_SECRET
openssl rand -hex 32

# 3. BACKUP_ENCRYPTION_KEY (bin/backup ke liye)
openssl rand -hex 32
```

---

## 5. Jin Cheezon ke Liye Koi API Key Nahi Chahiye (100% Free & Local)
- **Embeddings (`intfloat/multilingual-e5-small`):** `informers` gem ke through aapke server par locally chalta hai (koi OpenAI embedding key nahi chahiye).
- **Database + Vector Search (`PostgreSQL` + `pgvector`):** Self-hosted, free.
- **Background Jobs, Cache, Realtime (`Solid Queue`, `Solid Cache`, `Solid Cable`):** Postgres par hi chalte hain, Redis ya paid queue nahi chahiye.

---

## 6. Keys Add Karne ke Baad Restart Karein
`.env` update karne ke baad `bin/dev` ko `Ctrl+C` se band karke dobara `bin/dev` chalayein taaki naye environment variables load ho jayein.
