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

  resources :conversations, only: %i[index show update] do
    resources :messages, only: :create
    resources :notes, only: :create
    resources :tags, only: %i[create destroy]
  end

  resources :saved_replies, only: %i[index create destroy]
  resources :articles, except: :show
  resources :reports, only: :index

  get "support/:app_slug" => "public_help#new", as: :public_help
  post "support/:app_slug" => "public_help#create"

  namespace :admin do
    root to: "dashboard#index"
    resources :audit_logs, only: :index
    resources :apps, except: %i[show destroy] do
      member do
        post :rotate_signing_key
      end
      resources :data_tools, only: %i[create destroy]
      resources :memberships, only: %i[create destroy]
    end
  end

  get "help/:app_slug" => "help_center#index", as: :help_center
  get "help/:app_slug/:slug" => "help_center#show", as: :help_article

  get "widget" => "widget#show", as: :widget
  get "widget/sample" => "widget#sample", as: :widget_sample

  namespace :api do
    namespace :v1 do
      resources :widget_sessions, only: :create
      resources :messages, only: %i[index create]
      resources :attachments, only: %i[create show]
      resources :inbound_emails, only: :create
    end
  end

  root "home#index"
end
