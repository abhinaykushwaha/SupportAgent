Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Public onboarding & legal
  get "register" => "registrations#new", as: :register
  post "register" => "registrations#create"
  get "privacy" => "pages#privacy", as: :privacy
  get "terms" => "pages#terms", as: :terms
  get "contact" => "pages#contact", as: :contact
  post "contact" => "pages#create_contact"
  get "status" => "pages#status", as: :status

  # Customer Agent / App Owner auth
  resource :session, only: %i[new create destroy]
  resource :two_factor, only: %i[new create], controller: "two_factor"
  resources :invites, only: %i[new create] do
    collection do
      get :accept
      post :complete
    end
  end

  # Customer App Workspace (scoped strictly by app_id)
  resources :conversations, only: %i[index show update] do
    resources :messages, only: :create
    resources :notes, only: :create
    resources :tags, only: %i[create destroy]
  end
  resources :saved_replies, only: %i[index create destroy]
  resources :articles, except: :show
  resources :reports, only: :index
  resources :notifications, only: :index do
    member do
      get :open
      patch :toggle_read
    end
    collection do
      post :mark_all_read
      post :mark_all_unread
    end
  end
  get "app_settings" => "app_settings#index", as: :app_settings
  patch "app_settings/:id" => "app_settings#update", as: :update_app_setting
  post "app_settings/:id/generate_widget_signing_key" => "app_settings#generate_widget_signing_key", as: :generate_widget_signing_key_app_setting
  patch "app_settings/:id/agents/:agent_id" => "app_settings#update_agent", as: :update_app_agent_setting
  post "app_settings/:app_id/data_tools/rotate_signing_key" => "app_data_tools#rotate_signing_key", as: :rotate_app_data_api_key
  post "app_settings/:app_id/data_tools/discover" => "app_data_tools#discover", as: :discover_app_data_tools
  post "app_settings/:app_id/data_tools" => "app_data_tools#create", as: :app_data_tools
  patch "app_settings/:app_id/data_tools/:id" => "app_data_tools#update", as: :app_data_tool
  delete "app_settings/:app_id/data_tools/:id" => "app_data_tools#destroy"
  post "app_settings/:app_id/data_tools/:id/test" => "app_data_tools#test", as: :test_app_data_tool

  # Platform Owner / Super Admin Portal (separate PlatformAdmin auth)
  namespace :admin do
    get "login" => "sessions#new", as: :login
    post "login" => "sessions#create"
    delete "logout" => "sessions#destroy", as: :logout
    get "two_factor" => "two_factor#new", as: :two_factor
    post "two_factor" => "two_factor#create"

    root to: "dashboard#index"
    resources :audit_logs, only: :index
    resources :campaigns, except: :show do
      member { patch :toggle_active }
    end
    resources :plans, only: %i[index new create edit update] do
      member { patch :toggle_active }
    end
    resources :apps, except: %i[show destroy] do
      member do
        post :approve
        post :reject
        post :rotate_signing_key
        post :generate_widget_signing_key
      end
      resources :data_tools, only: %i[create update destroy] do
        collection { post :discover }
        member { post :test }
      end
      resources :memberships, only: %i[create destroy]
    end
  end

  get "help/:app_slug" => "help_center#index", as: :help_center
  get "help/:app_slug/status" => "pages#status", as: :app_status
  get "help/:app_slug/:slug" => "help_center#show", as: :help_article
  get "support/:app_slug" => "public_help#new", as: :public_help
  post "support/:app_slug" => "public_help#create"

  get "widget" => "widget#show", as: :widget
  get "widget/sample" => "widget#sample", as: :widget_sample

  namespace :api do
    namespace :v1 do
      resources :widget_sessions, only: :create
      resources :conversations, only: %i[index create] do
        member do
          patch :mark_read
        end
      end
      resources :messages, only: %i[index create]
      resources :articles, only: :index
      resources :attachments, only: %i[create show]
      resources :inbound_emails, only: :create
    end
  end

  root "home#index"
end
