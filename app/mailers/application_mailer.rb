class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "support@example-social.com")
  layout "mailer"
end
