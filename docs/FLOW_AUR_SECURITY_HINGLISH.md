# Customer Support Platform: Flow aur Security (Hinglish Guide)

## 1. System ke parts

| Part | Kaam |
| --- | --- |
| Widget | App ke andar chat box, jahan user message likhta hai |
| Dashboard | Support team ka inbox |
| API | Saare rules aur permission checks yahin hote hain |
| PostgreSQL | Users, chats, messages, articles |
| Solid Queue / Cable | Background jobs aur realtime events (database par) |
| File storage | Screenshots aur attachments (private) |
| AI module | Help articles se jawab banata hai |

```mermaid
flowchart LR
  U[User: Widget] -->|HTTPS| P[Caddy / Cloudflare]
  A[Agent: Dashboard] -->|HTTPS| P
  P --> API
  API --> DB[(PostgreSQL)]
  API --> R[(Solid Queue)]
  API --> F[(Private Files)]
  R --> AI[AI Module]
  AI --> DB
  AI -->|redacted text| LLM[LLM Provider]
```

**Golden rule:** browser ya mobile app par kabhi bharosa mat karo. Har check server par hoga.

## 2. Main flows

### Flow A: User verify kaise hota hai
```mermaid
sequenceDiagram
  participant W as Widget
  participant X as Aapka App Backend
  participant S as Support API
  W->>X: Support token do (user logged in hai)
  X->>W: Signed token (5 minute valid)
  W->>S: Token bhejo
  S->>S: Signature, expiry, app_id check
  S->>W: Sirf is user ki chat session
```
- Token aapka backend private key se sign karega. Support API ke paas sirf public key hogi.
- Widget se aaya `user_id` kabhi seedha accept nahi karna, warna koi bhi dusre ki chat padh sakta hai.

### Flow B: Message aur AI jawab
1. User message bhejta hai.
2. API check karta hai: valid session, rate limit, message size.
3. Message pehle database mein save hota hai, phir queue mein jata hai.
4. Safety rules chalte hain. Risky case ho to AI skip, seedha human.
5. OTP, password, card number jaisi cheezein redact hoti hain.
6. AI published help articles mein search karta hai.
7. Jawab mila to article link ke saath reply. Nahi mila ya error aaya to human.

### Flow C: Human handoff
1. Conversation status `bot` se `open` hota hai.
2. Priority aur tag lagte hain (jaise `hacked-account`, `urgent`).
3. Agent ko notification aur chhota summary milta hai.
4. Iske baad bot chup rehta hai.
5. Agent solve karke `resolved` karta hai.

| Case | Kaun handle karega |
| --- | --- |
| Settings, posting, privacy options | AI |
| Password reset | AI sirf official reset link dega |
| Hacked account, suspension, billing | Human |
| Self-harm risk, child safety, dhamki | Human, turant |

### Flow D: Locked-out user
1. Public help form bharta hai (spam protection ke saath).
2. Email verify hota hai aur ticket banta hai.
3. Agent identity check karta hai, fixed process se.

**Dhyan rahe:** sirf email se message aana account ownership ka proof nahi hai. Purani chat history ya account details email par mat bhejo jab tak identity confirm na ho.

### Flow E: File upload
1. Size aur type check (sirf allowed formats).
2. File ka naam badlo, private storage mein rakho.
3. Malware scan.
4. Download ke liye permission check ke baad short-time link.

## 3. Customer data kaise secure rahega

### Data ko categories mein baanto
| Level | Example | Rule |
| --- | --- | --- |
| Bahut sensitive | Password, OTP, card number, ID proof | Maango hi mat; ID proof zaroori ho to alag, restricted aur jaldi delete |
| Personal | Naam, email, phone, chat | Encrypt, limited access |
| Public | Help articles | Sab padh sakte hain |

### Protection layers
- **Raaste mein:** har jagah HTTPS / WSS.
- **Storage mein:** disk aur backup encryption; zyada sensitive fields ke liye alag field encryption.
- **Access:** agent ko sirf apne kaam ka data. Admin bahut kam log. Sabke liye 2FA.
- **App isolation:** har query mein `app_id` filter, saath mein database Row-Level Security.
- **Secrets:** `.env` ya secret manager mein, git mein kabhi nahi.
- **Network:** database internet par open nahi.
- **Audit log:** kisne, kab, kaunsi chat dekhi ya badli.
- **Logs:** message content aur tokens log mat karo.

### Common attacks aur bachav
| Attack | Bachav |
| --- | --- |
| Dusre user ki chat dekhna | Har request par ownership check |
| Chat mein malicious script (XSS) | Message escape karo, CSP lagao |
| SQL injection | Parameterized queries, input validation |
| AI ko behkana (prompt injection) | AI ke paas account badalne ka koi tool hi nahi |
| Spam aur bot flood | Rate limit, CAPTCHA |
| Agent account hack | 2FA, session expiry, login alerts |
| Fake agent / social engineering | Agent kabhi password ya OTP na maange |

## 4. AI aur privacy
- AI provider ek third party hai. Use sirf zaroori, redacted text bhejo.
- Redaction 100% perfect nahi hota, isliye provider ki data policy aur retention settings check karo.
- Privacy policy mein batao ki AI use hota hai.
- Testing mein sirf fake data.

## 5. Data retention aur user rights
- Decide karo chat kitne time rakhni hai (example: resolved ke 12 mahine baad delete; lawyer se confirm karo).
- User apna data dekhne ya delete karne ki request kar sake.
- Delete mein database, files aur AI search data shaamil ho; backups apne schedule par expire hon.
- India ka DPDP Act aur CERT-In ke incident reporting rules check karo. CERT-In ki deadline bahut chhoti hai (6 ghante), isliye process pehle se ready rakho.

## 6. Data leak ho jaye to
1. Affected access band karo aur keys badlo.
2. Logs sambhal kar rakho.
3. Pata karo kya aur kiska data gaya.
4. Law ke hisaab se authorities aur users ko batao.
5. Root cause fix karo.

## 7. Build ka order
Foundation → Login aur permissions → Realtime chat → Widget → Agent inbox → Help center → AI aur handoff → Email → Security testing → Chhota launch.

Security last mein jodne wali cheez nahi hai: har phase mein permission tests likho.

## 8. Launch se pehle checklist
- [ ] User A, User B ki chat nahi dekh sakta (test kiya)
- [ ] Saare agents par 2FA on
- [ ] Database public nahi
- [ ] Backup restore karke dekha
- [ ] Redaction aur handoff tests pass
- [ ] Rate limits on
- [ ] Privacy policy aur retention rule ready
- [ ] Kisi experienced developer ne security review kiya

**Note:** koi bhi system 100% secure nahi hota. Regular updates, monitoring aur review zaroori hai.
