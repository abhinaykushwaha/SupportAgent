# Integrating VindhyaSpaces (`localhost:3001`) with SupportDesk (`localhost:3000`)

`SupportDesk` is already seeded with the **`vindhyaspaces`** app (`allowed_domains`: `http://localhost:3001`, `http://127.0.0.1:3001`), 5 published help articles, 2 saved replies, a `get_account_status` data tool, and a sample conversation.

---

## 1. Run Both Apps Side-by-Side
1. **SupportDesk (`SupportAgent`) on port `3000`:**
   ```bash
   bin/dev
   ```
   - Home page: `http://localhost:3000/`
   - Help Center: `http://localhost:3000/help/vindhyaspaces`
   - Locked-Out Form: `http://localhost:3000/support/vindhyaspaces`
   - Widget Sandbox: `http://localhost:3000/widget/sample?app=vindhyaspaces`
   - **Dev Admin Sign In** (`/session/new`):
     - Email: `admin@vindhyaspaces.local`
     - Password: `VindhyaAdmin123!` (you will set up TOTP 2FA on first login)

2. **VindhyaSpaces (`vindhyaspaces-rails`) on port `3001`:**
   ```bash
   cd ../vindhyaspaces-rails
   PORT=3001 bin/dev
   # or: bin/rails server -p 3001
   ```

---

## 2. Embed the SupportDesk Widget in `vindhyaspaces-rails`

1. **Add `jwt` to `vindhyaspaces-rails/Gemfile`:**
   ```ruby
   gem "jwt", "~> 3.5.0"
   ```
   Run `bundle install` inside `vindhyaspaces-rails`.

2. **Copy the dev ES256 private key to `vindhyaspaces-rails/.env` (development only):**
   The matching public key is already stored on the `vindhyaspaces` app in SupportDesk. The dev private key was generated at:
   `SupportAgent/tmp/dev_keys/vindhyaspaces_widget_es256_private.pem`

3. **Add a helper in `vindhyaspaces-rails/app/helpers/support_widget_helper.rb`:**
   ```ruby
   module SupportWidgetHelper
     def support_widget_token(user)
       return "" unless user

       pem = ENV["SUPPORT_WIDGET_PRIVATE_KEY"].presence ||
             File.read(Rails.root.join("../SupportAgent/tmp/dev_keys/vindhyaspaces_widget_es256_private.pem"))
       key = OpenSSL::PKey::EC.new(pem)
       now = Time.current.to_i

       JWT.encode(
         {
           sub: user.id.to_s,
           app_id: "vindhyaspaces",
           name: user.try(:name) || user.email,
           email: user.email,
           locale: I18n.locale.to_s,
           iat: now,
           exp: now + 300
         },
         key,
         "ES256"
       )
     end
   end
   ```

4. **Add the widget `<script>` before `</body>` in `vindhyaspaces-rails/app/views/layouts/application.html.erb`:**
   ```erb
   <% if current_user %>
     <script
       src="http://localhost:3000/widget.js"
       data-app="vindhyaspaces"
       data-host="http://localhost:3000"
       data-token="<%= support_widget_token(current_user) %>">
     </script>
   <% end %>
   ```

5. **Test End-to-End:**
   - Open `http://localhost:3001`, sign in to VindhyaSpaces, and click the floating **Support** button.
   - Send a message (e.g., *"How do I boost my property listing?"* or *"I need a refund"*).
   - Open `http://localhost:3000/conversations` (signed in as `admin@vindhyaspaces.local`) to view and reply in real time!
