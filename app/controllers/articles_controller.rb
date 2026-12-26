class ArticlesController < ApplicationController
  def index
    authorize Article
    @apps = policy_scope(App).order(:name)
    scope = policy_scope(Article).includes(:app).order(updated_at: :desc)
    scope = scope.where(app_id: params[:app_id]) if params[:app_id].present?
    scope = scope.where(status: params[:status]) if Article::STATUSES.include?(params[:status])
    @articles, @pagination = paginate(scope, per_page: 25)
  end

  def new
    @apps = policy_scope(App).order(:name)
    @article = Article.new(app: @apps.first, locale: "en", status: "draft")
    authorize @article
  end

  def create
    app = policy_scope(App).find(article_params[:app_id])
    @article = Article.new(article_params.merge(app: app, author: Current.agent))
    @article.published_at = Time.current if @article.status == "published"
    authorize @article

    if @article.save
      sync_chunks!(@article)
      AuditLog.create!(
        app: app,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "article.created",
        target_type: "Article",
        target_id: @article.id,
        created_at: Time.current
      )
      redirect_to articles_path, notice: "Article created."
    else
      @apps = policy_scope(App).order(:name)
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @article = Article.find_param!(params[:id])
    authorize @article
    @apps = policy_scope(App).order(:name)
  end

  def update
    @article = Article.find_param!(params[:id])
    authorize @article

    attrs = article_params.except(:app_id)
    attrs[:published_at] = attrs[:status] == "published" ? (@article.published_at || Time.current) : nil

    if @article.update(attrs)
      sync_chunks!(@article)
      AuditLog.create!(
        app_id: @article.app_id,
        actor_type: "Agent",
        actor_id: Current.agent.id,
        action: "article.updated",
        target_type: "Article",
        target_id: @article.id,
        created_at: Time.current
      )
      redirect_to articles_path, notice: "Article updated."
    else
      @apps = policy_scope(App).order(:name)
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @article = Article.find_param!(params[:id])
    authorize @article
    @article.destroy!
    redirect_to articles_path, notice: "Article deleted."
  end

  private

  def article_params
    params.require(:article).permit(:app_id, :title, :slug, :locale, :body, :status)
  end

  def sync_chunks!(article)
    if article.status == "published"
      Knowledge::EmbedderService.new.index_article!(article)
    else
      article.chunks.delete_all
    end
  end
end
