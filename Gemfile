source "https://rubygems.org"

ruby "4.0.10"

# Core Rails 8.1 monolith
gem "rails", "~> 8.1.4", ">= 8.1.4.1"
gem "pg", "~> 1.7.0"
gem "puma", "~> 8.2.1"
gem "thruster", "~> 0.1.29"

# Frontend (Hotwire + Propshaft + Importmap + Tailwind CSS)
gem "propshaft", "~> 1.3.2"
gem "tailwindcss-rails", "~> 4.7.1"
gem "importmap-rails", "~> 2.2.3"
gem "turbo-rails", "~> 2.0.23"
gem "stimulus-rails", "~> 1.3.4"

# Solid stack (database-backed Cable, Queue, Cache — no Redis)
gem "solid_cable", "~> 4.1.0"
gem "solid_queue", "~> 1.7.2"
gem "solid_cache", "~> 1.0.10"

# Vector search (pgvector + local ONNX embeddings)
gem "neighbor", "~> 0.3.2"
gem "informers", "~> 1.3.0"

# Auth, 2FA, Authorization, Signed Tokens
gem "bcrypt", "~> 3.1.20"
gem "rotp", "~> 6.4.0"
gem "rqrcode", "~> 3.2.0"
gem "pundit", "~> 2.5.2"
gem "jwt", "~> 3.5.0"

# Deployment
gem "kamal", "~> 2.13.0", require: false

group :development, :test do
  gem "debug", platforms: %i[ mri windows ]
  gem "dotenv-rails", "~> 3.2.0"
  gem "brakeman", "~> 8.1.1", require: false
  gem "bundler-audit", "~> 0.9.3", require: false
end

group :test do
  gem "capybara", "~> 3.40.0"
  gem "selenium-webdriver", "~> 4.55.0"
  gem "rubyzip", ">= 3.9.0"
end
