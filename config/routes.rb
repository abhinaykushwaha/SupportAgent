Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  resource :session, only: %i[new create destroy]
  resource :two_factor, only: %i[new create], controller: "two_factor"
  resources :invites, only: %i[new create] do
    collection do
      get :accept
      post :complete
    end
  end

  resources :conversations, only: %i[index show] do
    resources :messages, only: :create
  end

  namespace :api do
    namespace :v1 do
      resources :widget_sessions, only: :create
      resources :messages, only: %i[index create]
    end
  end

  root "conversations#index"
end
