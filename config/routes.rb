Rails.application.routes.draw do
  # Health check endpoint for Docker / Kamal / load balancers
  get "up" => "rails/health#show", as: :rails_health_check

  root "rails/health#show"
end
