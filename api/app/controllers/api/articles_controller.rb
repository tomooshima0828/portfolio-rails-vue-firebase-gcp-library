module Api
  # 記事の作成、一覧、詳細、編集、削除。一覧と詳細はログインなしで呼べ、ほかはログインが必要
  class ArticlesController < ApplicationController
    include FirebaseAuthenticatable

    before_action :authenticate_member!, only: %i[create update destroy]

    # 指定した ID の記事がないとき、Article.find が投げる例外を受けて、404 を返す
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

    def index
      articles = Article.order(created_at: :desc, id: :desc)
      render json: { articles: articles.map { |article| article_json(article) } }
    end

    def show
      render json: article_json(Article.find(params[:id]))
    end

    def create
      article = current_member.articles.build(article_params)
      if article.save
        render json: article_json(article), status: :created
      else
        render json: { errors: article.errors.to_hash }, status: :unprocessable_content
      end
    end

    # 自分の記事の中からだけ探す。他人の記事は見つからない扱いになり、rescue_from が 404 を返す
    def update
      article = current_member.articles.find(params[:id])
      if article.update(article_params)
        render json: article_json(article)
      else
        render json: { errors: article.errors.to_hash }, status: :unprocessable_content
      end
    end

    # update と同じく、自分の記事の中からだけ探す。
    # destroy! は、消せなかったときに例外を投げる(500 になる)。消えていないのに 204 を返さないため
    def destroy
      current_member.articles.find(params[:id]).destroy!
      head :no_content
    end

    private

    def article_params
      params.expect(article: [ :title, :body ])
    end

    # API の外に出す項目。articles にカラムが増えても、ここに足さない限り外に出ない
    def article_json(article)
      article.as_json(only: %i[id title body member_id created_at updated_at])
    end

    def render_not_found
      render json: { error: "not_found" }, status: :not_found
    end
  end
end
