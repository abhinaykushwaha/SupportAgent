# Models aur Data Flow Guide (Hinglish)

Is document mein SupportDesk ke **saare 18 ActiveRecord / Current models** ka role, relationships, aur end-to-end data flow simple Hinglish mein samjhaya gaya hai.

**Golden Rule:** Har app-specific table mein `app_id` hota hai. Ek app ka data (chats, contacts, articles, tags, tools) doosri app se 100% isolated rehta hai.

---

## 1. Poore System ka ER Diagram

```mermaid
erDiagram
  App ||--o{ AppMembership : has
  Agent ||--o{ AppMembership : has
  Agent ||--o{ AgentSession : has
  Agent ||--o{ AgentInvite : invites
  App ||--o{ Contact : has
  Contact ||--o{ WidgetSession : has
  App ||--o{ Conversation : has
  Contact ||--o{ Conversation : starts
  Agent ||--o{ Conversation : assigned_to
  Conversation ||--o{ Message : contains
  Conversation ||--o{ Note : has_internal
  Conversation ||--o{ ConversationTag : tagged
  Tag ||--o{ ConversationTag : used_in
  App ||--o{ SavedReply : has
  App ||--o{ Article : has
  Article ||--o{ Chunk : split_into
  App ||--o{ DataTool : registers
  App ||--o{ AuditLog : logs
```

---

## 2. Har Model ka Scene (Kaun Kya Karta Hai)

### A. Multi-App & Isolation Root
1. **`App` (`apps` table)**
   - **Scene:** Yeh root tenant model hai (jaise `Example Social` ya `VindhyaSpaces`).
   - **Kya rakhta hai:** `name`, `slug` (unique ID), `allowed_domains` (CSP `frame-ancestors` ke liye), `signing_public_key` (widget JWT verify karne ke liye), `data_api_base_url` + `data_api_private_key_pem` / `data_api_public_key_pem` (Phase 7B Data Tools ke liye), `ai_instructions`, `branding`, `active`.

### B. Support Team, Login & 2FA
2. **`Agent` (`agents` table)**
   - **Scene:** Support team ke humans (`role`: `"admin"` ya `"agent"`).
   - **Kya rakhta hai:** `email`, `password_digest` (`bcrypt`), `otp_secret` + `otp_required_for_login` (`rotp` TOTP 2FA), `active`, `last_login_at`.
3. **`AppMembership` (`app_memberships` table)**
   - **Scene:** Batata hai kaun sa `Agent` kis `App` ki chats dekh sakta hai.
   - **Security:** Normal `agent` sirf apni assigned `app_id` ki conversations dekh sakta hai (Pundit policies check karti hain). `admin` sab apps dekh sakta hai.
4. **`AgentSession` (`agent_sessions` table)**
   - **Scene:** Jab agent login karta hai to 12-ghante ka session banta hai.
   - **Security:** Database mein raw token nahi, sirf SHA-256 `token_digest` save hota hai. `otp_verified` jab tak `true` na ho, agent inbox nahi khol sakta.
5. **`AgentInvite` (`agent_invites` table)**
   - **Scene:** Sirf `admin` naye agent ko invite kar sakta hai (48-hour expiry, single-use `token_digest`). Invite accept karne par naya `Agent` + optional `AppMembership` banta hai.

### C. End-Users (Widget & Public Form)
6. **`Contact` (`contacts` table)**
   - **Scene:** App ka customer/user, hamesha `app_id` se scoped.
   - **Important distinction:**
     - **Verified Contact (`verified: true`):** App ke backend se signed ES256 JWT se aaya user (`external_user_id` set hota hai). Isko live chat + Data Tools access milta hai.
     - **Unverified Contact (`verified: false`):** Public locked-out form (`/support/:app_slug`) ya email se aaya user. Isko **koi data tool read ya purani history nahi milti**.
7. **`WidgetSession` (`widget_sessions` table)**
   - **Scene:** ES256 JWT verify hone ke baad widget ko milne wala 2-ghante ka bearer token (SHA-256 `token_digest` DB mein). Third-party cookies ki zaroorat nahi padti.

### D. Conversations, Messages & Agent Inbox
8. **`Conversation` (`conversations` table)**
   - **Scene:** Ek support thread/ticket.
   - **Key fields:**
     - `status`: `"bot"` (AI handle kar raha hai) → `"open"` (human queue) → `"pending"` → `"resolved"`.
     - `priority`: `"low"`, `"normal"`, `"high"`, `"critical"`.
     - `channel`: `"widget"`, `"email"`, ya `"web_form"`.
     - `bot_muted`: Handoff ke baad `true` ho jata hai taaki AI dobara beech mein na bole.
     - `email_thread_token`: Outbound/inbound email replies ko sahi conversation mein lane ke liye unique token.
     - `first_response_at` aur `resolved_at`: Reports mein SLA time calculate karne ke liye.
9. **`Message` (`messages` table)**
   - **Scene:** Conversation ke andar har message (`sender_type`: `"contact"`, `"agent"`, `"bot"`, `"system"`).
   - **Features:**
     - `client_message_id`: Retry karne par duplicate message na bane (`[:app_id, :conversation_id, :client_message_id]` unique index).
     - `read_at`: Read receipts ke liye.
     - `has_many_attached :attachments`: Active Storage files (UUID filename, max 10 MB, sirf safe MIME types).
10. **`Note` (`notes` table)**
    - **Scene:** Agent ke **private internal notes** (`app_id`, `conversation_id`, `agent_id`). User ko widget ya email mein kabhi nahi dikhte.
11. **`Tag` & `ConversationTag` (`tags`, `conversation_tags` tables)**
    - **Scene:** Per-app labels (jaise `self-harm`, `hacked-account`, `privacy-help`) jo queue filtering aur auto-handoff mein lagte hain.
12. **`SavedReply` (`saved_replies` table)**
    - **Scene:** Canned replies (`/boost-help`, `/payment-check`) jo agent inbox mein ek click mein insert kar sakta hai.

### E. Knowledge Base & AI Search
13. **`Article` (`articles` table)**
    - **Scene:** Help center articles (`status`: `"draft"` ya `"published"`, `locale`: `en`, `hi`, `gu`, `hi-Latn`).
    - **Rule:** Public help center aur AI bot **sirf `"published"` articles** hi dekh sakte hain; `"draft"` kabhi bahar nahi jata.
14. **`Chunk` (`chunks` table)**
    - **Scene:** Published article ke chhote-chhote 800-char hisse + `embedding` (`vector(384)` pgvector column via `neighbor` + `informers` `multilingual-e5-small`).
    - **Rule:** Jab article publish/update hota hai, chunks re-index hote hain; draft karne par chunks delete ho jate hain.

### F. Read-Only App Data Tools, Audit & Request State
15. **`DataTool` (`data_tools` table)**
    - **Scene:** Admin-registered read-only endpoints (jaise `get_account_status`).
    - **Security:** `allowed_fields` array batata hai ki app API ke response se sirf kaun se fields rakhne hain (baaki sab strip ho jata hai).
16. **`AuditLog` (`audit_logs` table)**
    - **Scene:** Security audit trail — kisne (`actor_type`, `actor_id`), kab (`created_at`), kya kiya (`action`: login, 2FA, conversation viewed/updated, handoff, data tool called, contact deleted, retention purged).
17. **`Current` (`ActiveSupport::CurrentAttributes`)**
    - **Scene:** Database table nahi hai; har HTTP/WebSocket request ke dauran current `agent`, `agent_session`, `contact`, `widget_session`, aur `app` ko safely store karta hai.

---

## 3. End-to-End Flow: Shuru se Aakhir Tak Kya Hota Hai

```mermaid
sequenceDiagram
  participant U as User (VindhyaSpaces :3001)
  participant W as Widget (:3000/widget)
  participant API as SupportDesk API
  participant AI as AI & Safety Layers
  participant AG as Agent Inbox

  U->>W: App ES256 JWT bhejta hai (postMessage)
  W->>API: POST /api/v1/widget_sessions
  API-->>W: Contact(verified:true) + WidgetSession token
  U->>API: POST /api/v1/messages (client_message_id)
  API->>API: Message DB mein save -> ActionCable broadcast
  API->>AI: Ai::BotResponderJob enqueue (agar status=bot)
  AI->>AI: 1. Redact -> 2. Keywords -> 3. Safeguard -> 4. Chunk search
  alt Safe how-to question
    AI-->>W: Bot Message + Help Article link
  else Risky / Handoff / Error
    AI->>AG: Conversation(status:open, bot_muted:true) + Tag + Alert
  end
  AG->>API: Agent reply -> WebSocket se seedha Widget mein
```

1. **User Widget Kholta Hai:** App apna 5-minute ES256 JWT bhejti hai → `VerifyTokenService` signature check karke `Contact` (`verified: true`) aur `WidgetSession` banata hai.
2. **User Message Bhejta Hai:** `Messages::CreateService` pehle `Message` save karta hai (duplicate-free `client_message_id` se), phir `ConversationChannel` par broadcast karta hai.
3. **AI & Safety Chalta Hai:** Agar `conversation.status == "bot"` aur `bot_muted == false`, to `Ai::BotResponderJob`:
   - Passwords/OTPs/tokens/cards redact karta hai (`Ai::Redactor`).
   - Multilingual keywords (`KeywordDetector`) aur `SafeguardClassifier` chalata hai.
   - Risky/handoff/error case mein `status: "open"`, `bot_muted: true` karke human ko bhejta hai (self-harm par `112` / `14416` helpline dikhata hai).
   - Safe how-to hone par `Chunk` table mein `app_id` + `published` filter ke saath vector search karta hai aur article link ke saath reply karta hai.
4. **Agent Inbox & Resolution:** Agent `/conversations` par `Note` (private), `Tag`, `SavedReply`, ya reply bhejta hai → `first_response_at` aur `resolved_at` record hote hain → `/reports` mein metrics dikhte hain.
5. **Retention & Deletion:** `Retention::PurgeJob` 12 mahine purani `resolved` chats clean karta hai, aur `Privacy::DeleteContactService` user deletion request par sirf us `app_id` ka data delete karta hai.

---

## 4. Owner / Super Admin ka Scene & App Registration Flow

SupportAgent ka **Owner / Admin** (`Agent` jiska `role == "admin"` ho) poore platform ko **`/admin`** (**Owner & Admin Console**) se control karta hai:

1. **Owner Console (`/admin`):**
   - Total `App`s, `Agent`s, `Conversation`s, aur `AuditLog`s ka overview.
   - Kaun sa agent active hai, kiska 2FA enabled hai, aur kis app se juda hai.
2. **Nayi App Register Karna (`/admin/apps/new` → `/admin/apps/:id/edit`):**
   - **Step 1:** App ka `name`, unique `slug` (`app_id`), `allowed_domains` (e.g. `http://localhost:3001`), `branding` (`welcome_text`, `primary_color`), aur `signing_public_key` (ES256 public key jo app ke backend tokens verify karegi) daalein.
   - **Step 2 (Widget Embed):** Edit page par ready-to-copy `<script src=".../widget.js">` snippet milta hai.
   - **Step 3 (Agents Assign Karna):** `AppMembership` ke through existing `Agent`s ko is app par assign/remove karein (ya `/invites/new` se naya agent invite karein).
   - **Step 4 (Data Tools):** `Generate / Rotate ES256 Keypair` dabakar Data API public key app team ko dein aur `DataTool` (e.g. `get_account_status` + `allowed_fields`) register karein.
3. **Security Audit Logs (`/admin/audit_logs`):**
   - Har login, 2FA, app creation, membership change, handoff, aur data tool call ka immutable log `app_id` aur `action` filter ke saath.
