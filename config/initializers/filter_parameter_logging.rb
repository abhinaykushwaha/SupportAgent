# Filter sensitive parameters and message contents from logs.
Rails.application.config.filter_parameters += [
  :passw, :secret, :token, :_key, :crypt, :salt, :certificate,
  :otp, :otp_secret, :ssn, :card_number, :cvv, :pin,
  :body, :content, :signing_public_key, :data_api_private_key_pem
]
