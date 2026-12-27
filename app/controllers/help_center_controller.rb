class HelpCenterController < ApplicationController
  skip_before_action :require_authenticated_agent
  before_action :load_app

  CATEGORIES = [
    { slug: "account-recovery", icon: "key", title: "Account Recovery", description: "Reset passwords, unlock suspended profiles, and recover lost 2FA access.", keywords: %w[login password unlock recovery 2fa access] },
    { slug: "security", icon: "shield", title: "Hacked & Security", description: "Secure compromised accounts, review active sessions, and spot phishing.", keywords: %w[hacked security phish session authenticator] },
    { slug: "verification", icon: "badge-check", title: "Verification & Badges", description: "Blue check eligibility, ID verification, and creator badge renewals.", keywords: %w[verify verification blue badge check] },
    { slug: "posts-visibility", icon: "eye", title: "Posts & Visibility", description: "Understand reach, replies, media uploads, and content appeals.", keywords: %w[post reply visibility appeal media] },
    { slug: "safety-reporting", icon: "flag", title: "Safety & Harassment", description: "Report impersonation, abuse, threats, or urgent safety concerns.", keywords: %w[report abuse harassment impersonation safety block] },
    { slug: "billing-payouts", icon: "credit-card", title: "Billing & Payouts", description: "Subscriptions, creator revenue share, invoices, and refund policies.", keywords: %w[billing payment subscription payout refund] }
  ].freeze

  def index
    scope = @app.articles.published
    scope = scope.where(locale: params[:locale]) if params[:locale].present?

    @categories = CATEGORIES
    @active_category = CATEGORIES.find { |c| c[:slug] == params[:category] }
    @trending_articles = scope.order(updated_at: :desc).limit(4)

    if params[:q].present?
      results = Knowledge::SearchService.new.call(
        app_id: @app.id,
        query: params[:q],
        locale: params[:locale].presence,
        limit: 12
      )
      @articles = results.map { |r| r[:article] }
    elsif @active_category
      pattern = @active_category[:keywords].join("|")
      @articles, @pagination = paginate(scope.where("title ~* ? OR body ~* ?", pattern, pattern).order(:title), per_page: 20)
    else
      @articles, @pagination = paginate(scope.order(:title), per_page: 20)
    end
  end

  def show
    scope = @app.articles.published
    @article = if params[:locale].present?
      scope.find_by!(slug: params[:slug], locale: params[:locale])
    else
      scope.find_by!(slug: params[:slug])
    end

    @related_articles = scope.where(locale: @article.locale).where.not(id: @article.id).order(:title).limit(3)
    @read_minutes = [(@article.body.to_s.split.size / 180.0).ceil, 1].max
    @toc_headings = extract_headings(@article.body)
  rescue ActiveRecord::RecordNotFound
    render plain: "Article not found", status: :not_found
  end

  private

  def load_app
    @app = App.approved.find_by(slug: params[:app_slug].to_s)
    if @app.nil?
      render plain: "Help center not found", status: :not_found
      return
    end

    resolve_active_campaign(app: @app)
  end

  def extract_headings(body)
    body.to_s.lines.filter_map do |line|
      stripped = line.strip
      if stripped.start_with?("## ", "### ")
        text = stripped.sub(/\A#+\s+/, "")
        { title: text, anchor: text.parameterize }
      end
    end
  end
end
