module Api
  # ログインした会員のブックマーク。記事ごとのブックマークの確認、作成、削除と、ブックマークした記事の一覧。すべてログインが必要
  class BookmarksController < ApplicationController
    include FirebaseAuthenticatable
    include ArticleListRenderable

    before_action :authenticate_member!
    before_action :set_article, only: %i[show create destroy]

    # 指定した ID の記事がないとき、Article.find が投げる例外を受けて、404 を返す
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

    # ブックマークした新しい順に並べ、page で指定したページの記事と、ページの情報を返す。
    # ブックマークした日時が同じなら、ブックマークの id の大きい順にする
    def index
      render_article_list(current_member.bookmarked_articles.order(bookmarks: { created_at: :desc, id: :desc }))
    end

    # ブックマーク済みなら 204、していなければ 404
    def show
      if current_member.bookmarks.exists?(article: @article)
        head :no_content
      else
        render_not_found
      end
    end

    # 新しく作ったときは 201、すでにあったときは作らずに 200。
    # create_or_find_by! は、先に行を作ろうとし、一意のインデックスで拒まれたら、既にある行を探す。
    # 同じ会員の2つのリクエストがほぼ同時に届いても、エラーにならない
    def create
      bookmark = current_member.bookmarks.create_or_find_by!(article: @article)
      render json: bookmarks_count_json, status: bookmark.previously_new_record? ? :created : :ok
    end

    # ブックマークがなければ、何も消さずに 200
    def destroy
      current_member.bookmarks.find_by(article: @article)&.destroy!
      render json: bookmarks_count_json
    end

    private

    def set_article
      @article = Article.find(params[:article_id])
    end

    # counter cache は DB の上で数を足し引きするので、読み直して、新しい数を返す
    def bookmarks_count_json
      { bookmarks_count: @article.reload.bookmarks_count }
    end

    def render_not_found
      render json: { error: "not_found" }, status: :not_found
    end
  end
end
