# Tech, Cost, Safety aur Preparation Guide (Hinglish)

Prices December 2026 ke web sources se hain aur USD mein hain. Kharidne se pehle official page par confirm karo.

## 1. Kya use karenge, kyun, aur cost

| Kaam | Tool | Free | Paid |
| --- | --- | --- | --- |
| Backend | Ruby on Rails 8.1 | Free | - |
| Agent dashboard | Hotwire (Turbo, Stimulus) | Free | - |
| Chat widget | JS loader + Rails iframe | Free | - |
| Realtime chat | Action Cable + Solid Cable | Free | - |
| Database + AI search | PostgreSQL + pgvector | Free, self-host | Managed database alag se |
| Queue / cache | Solid Queue + Solid Cache | Free | - |
| Embeddings | multilingual-e5-small | Free, apne server par | - |
| AI jawab | Groq `gpt-oss-120b` | Limited free plan | $0.15 input, $0.60 output per 1M tokens |
| Safety classifier | Groq `gpt-oss-safeguard-20b` (preview) | Limited free plan | $0.075 input, $0.30 output per 1M tokens |
| Second safety check (optional) | OpenAI Moderation API | Free, rate limits ke saath | - |
| Files | Cloudflare R2 | 10 GB/month | $0.015 per GB/month |
| Email | Brevo | 300 emails/din, footer ke saath | $9/month se |
| Server | Oracle Free (testing), VPS (launch) | Testing ke liye | Lagbhag $10-40/month (andaza) |
| HTTPS, protection | Caddy, Cloudflare | Free plan | Advanced features paid |
| Monitoring | Uptime Kuma, GlitchTip | Free, self-host | Hosting cost |
| Code, CI | GitHub | Free plan | Team features paid |

**Dhyan do:** Groq free limit ke reports alag-alag hain (100 ya 1,000 requests per din). Apne console mein check karo. Preview model kabhi bhi badal sakta hai, isliye usko config se switch karne layak rakho.

### AI cost ka example
Maan lo ek jawab = 3,000 input + 500 output tokens, yaani lagbhag $0.00075.

| AI jawab per month | Lagbhag model cost |
| --- | --- |
| 1,000 | $0.75 |
| 10,000 | $7.50 |
| 1,00,000 | $75 |

Safety check ka kharcha alag hai (10,000 messages par lagbhag $1-2). Sabse bada kharcha usually **human support team aur developer time** hota hai, software nahi.

## 2. Harmful cheezein detect kaise hongi

Sirf ek tareeke par bharosa mat karo. Layers lagao:

```mermaid
flowchart TD
  M[User message] --> K[1. Keywords aur patterns]
  K --> C[2. Safety classifier]
  C --> H{Risk?}
  H -->|Critical / High| A[Human queue + alert]
  H -->|Unsure ya error| A
  H -->|Safe| AI[AI jawab]
  AI --> O[3. Jawab ki bhi checking]
  O --> U[User]
```

1. **Keywords / regex:** turant aur free. English, Hindi, Gujarati aur Hinglish teeno-chaaron mein list banao (jaise "suicide", "mar jana chahta", "account hack ho gaya").
2. **Safety classifier:** `gpt-oss-safeguard` ko apni policy likh kar do. Woh category aur reason batata hai.
3. **AI output check:** bot ka jawab bhejne se pehle check.
4. **User button:** "Human se baat karo" aur "Report urgent issue" hamesha dikhe.
5. **Agent override:** agent priority badal sake.

Message redact karke hi bahar bhejo. Poori conversation ka context check karo, sirf aakhri message nahi.

### Classifier se expected output
```json
{"category": "self_harm", "severity": "critical", "reason": "user ne khud ko nuksan ki baat ki"}
```
Output galat format mein ho ya call fail ho, to human ke paas bhejo.

### Categories aur action

| Category | Level | Action | Target response (proposal) |
| --- | --- | --- | --- |
| Suicide / self-harm | Critical | Turant helpline dikhao, on-call human ko alert | 5 minute |
| Child safety | Critical | Trained person, restricted access | 5 minute |
| Violence ki dhamki | Critical | On-call alert | 15 minute |
| Hacked account | High | Priority queue | 1 ghanta |
| Harassment, impersonation | High | Priority queue | 4 ghante |
| Billing, appeal | Normal | Normal queue | 24 ghante |
| How-to sawaal | Low | AI | Turant |

**Self-harm message par bot kya kahe (example):**
> Aap akele nahi hain. Agar abhi khatra hai to 112 par call karein. Tele-MANAS 14416 par bhi baat kar sakte hain. Hamari team ko bhi abhi bataya ja raha hai.

India ke bahar ke users ke liye unke desh ki helpline rakho.

**Child safety:** aisi images kisi AI ya moderation API par mat bhejo, download ya forward mat karo. Access band karo, law ke hisaab se evidence preserve aur report karo (cybercrime.gov.in). Lawyer ke saath process pehle se likho.

**Phone call:** Version 1 mein handoff chat ke andar hoga aur on-call agent ko alert jayega. Phone / voice calling chahiye to woh alag paid phase hai.

### Testing
- Har category ke 50+ test messages har language mein, Hinglish, typos aur mazaak wale bhi ("is bug ne maar dala").
- Sabse zaroori number: **kitne asli risk cases miss hue**. Kuch false alarm chalenge, miss nahi.
- Koi system 100% detect nahi karta. Har hafte sample chats human review kare.

## 3. Build steps

| Step | Kaam | Andaza (1 developer) |
| --- | --- | --- |
| 1 | Requirements, data list, safety policy | 1 week |
| 2 | Foundation, database, login, permissions | 2 weeks |
| 3 | Realtime chat aur widget | 3 weeks |
| 4 | Agent inbox | 3 weeks |
| 5 | Help center, AI, safety, handoff | 3 weeks |
| 6 | Email, reports, security testing, pilot | 2-4 weeks |

Total lagbhag 14-16 weeks.

## 4. Preparation checklist
- [ ] 30-50 common sawaal aur sahi jawab
- [ ] Safety policy aur escalation contacts
- [ ] 24/7 on-call kaun hoga (critical cases ke liye)
- [ ] Domain, server, GitHub, Groq, email accounts
- [ ] Privacy policy, terms, data retention rule
- [ ] Legal review: DPDP Act, CERT-In, child safety reporting
- [ ] Agent training: identity verify kaise karni hai, password/OTP kabhi nahi maangna

## 5. Challenges aur solution

| Challenge | Solution |
| --- | --- |
| AI galat jawab de | Sirf help articles se jawab, warna human |
| Risk case miss ho | Layers, testing, human review, user button |
| Hinglish / Gujarati samajhna | Apne test examples se har model check karo |
| Raat ko critical case | On-call rota, na ho to helpline turant dikhao aur saaf batao ki team kab dekhegi |
| Free limit khatam | Paid plan, fallback to human |
| Account takeover ki koshish | Fixed identity process, AI ke paas koi account power nahi |
| Spam / traffic spike | Rate limits, queue |
| Server down | Backups, monitoring, rollback plan |
| Agents par mental stress | Rotation, training, sensitive content blur |

## 6. Launch kab karein
Jab permission tests pass hon, backup restore ho chuka ho, safety tests review ho chuke hon, on-call ready ho, aur ek experienced developer ne security check kar liya ho. Pehle chhote group ke saath launch karo.
