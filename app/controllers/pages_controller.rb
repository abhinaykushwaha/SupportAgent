class PagesController < ApplicationController
  skip_before_action :require_authenticated_agent
  rate_limit to: 5, within: 5.minutes, only: :create_contact, with: -> { redirect_to contact_path, alert: "Too many submissions. Please wait a few minutes." }

  def privacy
  end

  def terms
  end

  def contact
  end

  def create_contact
    if params[:website].present?
      redirect_to contact_path, notice: "Thank you! Your message has been received."
      return
    end

    name = params[:name].to_s.strip
    email = params[:email].to_s.strip.downcase
    topic = params[:topic].to_s.strip.presence || "Product Demo"
    message = params[:message].to_s.strip

    if name.blank? || !email.match?(URI::MailTo::EMAIL_REGEXP) || message.blank?
      flash.now[:alert] = "Please enter your name, a valid email address, and your message."
      render :contact, status: :unprocessable_entity
      return
    end

    Rails.logger.info("[ContactForm] topic=#{topic} from=#{email}")
    redirect_to contact_path, notice: "Thanks, #{name}! Our team received your #{topic.downcase} inquiry and will reply to #{email} shortly."
  end

  def status
    @app = App.approved.find_by(slug: params[:app_slug].to_s) if params[:app_slug].present?
  end
end
