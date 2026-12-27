class PublicHelpController < ApplicationController
  skip_before_action :require_authenticated_agent
  before_action :load_app
  before_action :load_suggestions, only: %i[new create]
  rate_limit to: 5, within: 5.minutes, only: :create, with: -> { redirect_to public_help_path(app_slug: params[:app_slug]), alert: "Too many requests. Please wait a few minutes." }

  ISSUE_TYPES = [
    ["Account Access & Login", "account_access"],
    ["Hacked or Compromised Account", "hacked_account"],
    ["Verification & Blue Check", "verification"],
    ["Harassment or Impersonation Report", "safety_report"],
    ["Billing & Creator Payouts", "billing"],
    ["Post Visibility & Appeals", "appeals"],
    ["Other Question", "other"]
  ].freeze

  PLATFORMS = [
    ["Web Browser", "web"],
    ["iOS App", "ios"],
    ["Android App", "android"]
  ].freeze

  def new
  end

  def create
    # Honeypot spam check
    if params[:website].present?
      redirect_to public_help_path(app_slug: @app.slug), notice: "Your request has been received."
      return
    end

    email = params[:email].to_s.strip.downcase
    subject = params[:subject].to_s.strip.truncate(200)
    body = params[:body].to_s.strip
    issue_type = params[:issue_type].to_s.strip.presence
    platform = params[:platform].to_s.strip.presence

    if !email.match?(URI::MailTo::EMAIL_REGEXP) || subject.blank? || body.blank?
      flash.now[:alert] = "Please provide a valid email, subject, and message."
      render :new, status: :unprocessable_entity
      return
    end

    meta_lines = []
    meta_lines << "Issue Type: #{issue_type.humanize}" if issue_type
    meta_lines << "Platform: #{platform.upcase}" if platform
    full_body = meta_lines.any? ? "#{meta_lines.join(' • ')}\n\n#{body}" : body

    # Public help form contacts are ALWAYS unverified (no data reads, no prior history exposure)
    contact = Contact.find_by(app_id: @app.id, email: email) ||
              Contact.create!(app: @app, email: email, name: params[:name].to_s.strip.presence, verified: false, locale: "en")

    conversation = Conversation.create!(
      app: @app,
      contact: contact,
      status: "open",
      priority: issue_type == "hacked_account" || issue_type == "safety_report" ? "high" : "normal",
      channel: "web_form",
      subject: subject,
      bot_muted: true,
      last_message_at: Time.current
    )

    result = Messages::CreateService.new(
      conversation: conversation,
      sender: contact,
      body: full_body
    ).call

    if params[:attachment].present? && result[:message]
      result[:message].attachments.attach(params[:attachment])
    end

    ConversationMailer.ticket_confirmation(conversation).deliver_later
    Notifications::DispatchService.notify_conversation!(
      conversation: conversation,
      kind: "web_form",
      title: "New request #{conversation.chat_number}",
      body: subject
    )

    flash[:submitted_ticket] = conversation.chat_number
    redirect_to public_help_path(app_slug: @app.slug), notice: "Support request #{conversation.chat_number} submitted. Check your email."
  end

  private

  def load_app
    @app = App.approved.find_by(slug: params[:app_slug].to_s)
    if @app.nil?
      render plain: "Support form not found", status: :not_found
      return
    end

    resolve_active_campaign(app: @app)
  end

  def load_suggestions
    @suggested_articles = @app.articles.published.order(updated_at: :desc).limit(5)
  end
end
