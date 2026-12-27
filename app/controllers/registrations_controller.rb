class RegistrationsController < ApplicationController
  skip_before_action :require_authenticated_agent
  rate_limit to: 5, within: 10.minutes, only: :create, with: -> { redirect_to register_path, alert: "Too many registration attempts. Please try again later." }

  PRIVACY_POLICY_VERSION = "2026-12".freeze

  def new
    @plans = Plan.catalog
    @selected_plan = Plan.find_by(slug: params[:plan].to_s, active: true) || @plans.first
  end

  def create
    @plans = Plan.catalog
    @selected_plan = Plan.find_by(id: params[:plan_id], active: true) || @plans.first

    unless params[:accept_terms] == "1"
      flash.now[:alert] = "You must accept the Privacy Policy and Terms of Service to register an app."
      render :new, status: :unprocessable_entity
      return
    end

    domains = params[:allowed_domains_text].to_s.split(/[\n,]+/).map(&:strip).reject(&:blank?).uniq
    owner_email = params[:owner_email].to_s.strip.downcase

    ActiveRecord::Base.transaction do
      @app = App.create!(
        name: params[:app_name].to_s.strip,
        slug: params[:app_slug].to_s.strip.downcase,
        plan: @selected_plan,
        allowed_domains: domains,
        owner_email: owner_email,
        branding: { "primary_color" => "#0f172a", "welcome_text" => "How can we help?" },
        approval_status: "pending",
        active: false,
        terms_accepted_at: Time.current,
        privacy_policy_version: PRIVACY_POLICY_VERSION
      )

      @owner = Agent.create!(
        app: @app,
        name: params[:owner_name].to_s.strip,
        email: owner_email,
        password: params[:password],
        role: "admin",
        active: true
      )

      AppMembership.create!(app: @app, agent: @owner, role: "admin")

      AuditLog.create!(
        app: @app,
        actor_type: "Agent",
        actor_id: @owner.id,
        action: "app.registration_submitted",
        target_type: "App",
        target_id: @app.id,
        metadata: { plan: @selected_plan&.slug, privacy_policy_version: PRIVACY_POLICY_VERSION },
        ip_address: request.remote_ip,
        created_at: Time.current
      )
    end

    render :submitted, status: :created
  rescue ActiveRecord::RecordInvalid => e
    flash.now[:alert] = e.record.errors.full_messages.to_sentence
    render :new, status: :unprocessable_entity
  end
end
