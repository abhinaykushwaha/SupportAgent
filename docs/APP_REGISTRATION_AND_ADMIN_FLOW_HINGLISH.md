# Platform Admin, App Registration & Plans Flow (Hinglish Guide)

Is guide mein samjhaya gaya hai ki **SupportDesk ka Platform Owner (`PlatformAdmin`)**, **Customer Apps (`App` + `Agent`)**, **Plans (`Plan`)**, aur **Self-Serve App Registration (`/register`)** kaise kaam karte hain.

---

## 1. Do Alag Roles: Platform Owner vs Customer App

| Role | Table | Login URL | Kya Dekh / Kar Sakta Hai |
| --- | --- | --- | --- |
| **Platform Owner** | `platform_admins` + `platform_admin_sessions` | `/admin/login` (direct URL, public navbar par nahi) | Saare apps, pending registrations **Approve/Reject**, Plans, ES256 Data Tools, aur global `AuditLog`. |
| **Customer App Admin / Agent** | `agents` + `agent_sessions` + `app_memberships` | `/session/new` | **Sirf apni assigned `app_id`** ka Inbox, Articles, Saved Replies, Reports, aur `/app_settings`. Kisi doosri app ya `/admin` ko kabhi nahi dekh sakta. |

**Security:**
- `PlatformAdmin` ke liye **alag cookie** (`platform_admin_session_token`), 8-hour TTL, mandatory **TOTP 2FA** (`/admin/two_factor` par inline SVG QR code), aur `rate_limit` (5 attempts / 5 min) lagta hai.
- Customer `Agent` ke paas agar `role: "admin"` bhi ho, tab bhi woh sirf **apne app** ka admin hota hai — `Admin::BaseController` use `/admin/*` par bilkul allow nahi karta.

---

## 2. New App Registration Flow (`/register`)

```mermaid
sequenceDiagram
  participant C as New App Owner
  participant R as /register (Public)
  participant PA as PlatformAdmin (/admin)
  participant DB as PostgreSQL

  C->>R: Plan + App Name/Slug + Domains + Owner Info + Privacy Policy Checkbox
  R->>DB: App(approval_status: "pending", active: false, terms_accepted_at) + Agent + AppMembership
  Note over R,DB: Pending app ka widget aur AI band rehta hai
  PA->>PA: /admin/login + TOTP 2FA
  PA->>DB: Approve App -> approval_status: "approved", active: true, approved_at
  C->>DB: /session/new + 2FA -> Apni App ka Inbox & /app_settings khulta hai
```

### Step-by-Step:
1. **Home Page (`/`) & Plans (`#plans`):**
   - Customer Plans (`Starter`, `Growth`, `Scale`) dekhta hai (`Plan.catalog`) aur **"Register Your App"** ya **"Start with Growth"** par click karta hai.
2. **Registration Form (`/register`):**
   - Plan select karta hai, App Name, Slug (`app_id`), Allowed Domains, aur Owner email/password bharta hai.
   - **Privacy Policy Acceptance (`/privacy`)** checkbox mandatory hai — DB mein `terms_accepted_at` aur `privacy_policy_version` save hota hai.
   - App `approval_status: "pending"` aur `active: false` par create hoti hai.
3. **Platform Admin Approval (`/admin`):**
   - Aap `/admin/login` (+ 2FA) se login karke **Pending App Registrations** dekhte hain.
   - **Approve** karne par `approval_status: "approved"`, `active: true`, `approved_at`, aur `approved_by_admin_id` set hota hai.
   - **Reject** karne par `approval_status: "rejected"` aur `active: false` rehta hai.
4. **Customer Onboarding Complete:**
   - Approved hone ke baad customer `/session/new` (+ 2FA) par login karke `/app_settings` se apna `<script src=".../widget.js">` snippet aur ES256 key configure karta hai.

---

## 3. Plans & Feature Quotas (`Plan` model)

`vindhyaspaces-rails` ki tarah `Plan` table DB-driven hai:
- **`starter`** (₹0/mo): 2 agents, 500 chats/mo, human support + email threading.
- **`growth`** (₹1,499/mo, Popular): 10 agents, 10,000 chats/mo, AI Bot + Safety + `pgvector` Search + Read-Only Data Tools.
- **`scale`** (₹4,999/mo): 100 agents, 100,000 chats/mo, full stack.

Platform Admin `/admin/plans` se kisi bhi plan ko enable/disable kar sakta hai.
