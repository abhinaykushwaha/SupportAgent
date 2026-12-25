class PublicHelpController < ApplicationController
  skip_before_action :require_authenticated_agent
  before_action :load_app
  rate_limit to: 5, within: 5.minutes, only: :create, with: -> { redirect_to public_help_path(app_slug: params[:app_slug]), alert: "Too many requests. Please wait a few minutes." }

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

    if !email.match?(URI::MailTo::EMAIL_REGEXP) || subject.blank? || body.blank?
      flash.now[:alert] = "Please provide a valid email, subject, and message."
      render :new, status: :unprocessable_entity
      return
    end

    # Public help form contacts are ALWAYS unverified (no data reads, no prior history exposure)
    contact = Contact.find_by(app_id: @app.id, email: email) ||
              Contact.create!(app: @app, email: email, name: params[:name].to_s.strip.presence, verified: false, locale: "en")

    conversation = Conversation.create!(
      app: @app,
      contact: contact,
      status: "open",
      priority: "normal",
      channel: "web_form",
      subject: subject,
      bot_muted: true,
      last_message_at: Time.current
    )

    Messages::CreateService.new(
      conversation: conversation,
      sender: contact,
      body: body
    ).call

    ConversationMailer.ticket_confirmation(conversation).deliver_later

    redirect_to public_help_path(app_slug: @app.slug), notice: "Support request #{conversation.chat_number} submitted. Check your email."
  end

  private

  def load_app
    @app = App.approved.find_by(slug: params[:app_slug].to_s)
    render plain: "Support form not found", status: :not_found if @app.nil?
  end
end
