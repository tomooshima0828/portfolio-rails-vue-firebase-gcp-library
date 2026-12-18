module Api
  # 記事の作成、一覧、詳細、編集、削除。一覧と詳細はログインなしで呼べ、ほかはログインが必要
  class ArticlesController < ApplicationController
    include FirebaseAuthenticatable

    before_action :authenticate_member!, only: %i[create update destroy]

    # 指定した ID の記事がないとき、Article.find が投げる例外を受けて、404 を返す
    rescue_from ActiveRecord::RecordNotFound, with: :render_not_found

    # 一覧の1ページに返す記事の件数
    PER_PAGE = 20
    # 一覧で返す、本文の抜粋の文字数
    EXCERPT_LENGTH = 100

    # 記事を新しい順に並べ、page で指定したページの記事と、ページの情報を返す。tag を指定したときは、そのタグの記事だけにする。
    # q を指定したときは、タイトルか本文に q の語をすべて含む記事だけにする
    def index
      page = page_param
      articles = filtered_articles
      total_count = articles.count
      total_pages = total_count.ceildiv(PER_PAGE) # ceildiv は、割り算をして、余りがあれば切り上げるメソッド
      # 最後のページより後なら、記事を探す SQL は実行しない。
      # 非常に大きい page では、OFFSET が DB の整数(bigint)の上限を超えてエラーになるため
      # includes は、記事ごとにタグを読む SQL を実行せず、ページの記事のタグをまとめて読む(N+1 を防ぐ)
      page_articles =
        if page <= total_pages
          articles.includes(:tags).order(created_at: :desc, id: :desc).limit(PER_PAGE).offset((page - 1) * PER_PAGE)
        else
          []
        end

      render json: {
        articles: page_articles.map { |article| article_summary_json(article) },
        meta: { page:, per_page: PER_PAGE, total_count:, total_pages: }
      }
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
      params.expect(article: [ :title, :body, tag_names: [] ])
    end

    # tag と q で記事を絞る。どちらも、空なら絞らない。
    # tag を指定したときは、そのタグが付いた記事だけに絞る。タグがなければ、記事を探す SQL を実行せずに、空の一覧にする
    def filtered_articles
      articles = Article.all

      name = params[:tag]
      if name.present?
        tag = Tag.find_by(name:)
        return Article.none unless tag

        articles = articles.joins(:article_tags).where(article_tags: { tag_id: tag.id })
      end

      # 語ごとに、「タイトルか本文に含む」の条件を足す。where を重ねると AND になるので、すべての語を含む記事が残る。
      # sanitize_sql_like は、ILIKE で特別な意味を持つ % _ \ を、文字そのものとして探すように変える
      search_words.each do |word|
        articles = articles.where("articles.title ILIKE :pattern OR articles.body ILIKE :pattern",
                                  pattern: "%#{Article.sanitize_sql_like(word)}%")
      end
      articles
    end

    # 例:
    #   ?q=Vue　Rails(全角の空白) → ["Vue", "Rails"]
    #   ?q= Rails  N+1           → ["Rails", "N+1"]
    #   ?q=(空白だけ)、q なし      → []
    #   ?q[]=Vue(配列)           → []
    def search_words
      q = params[:q]
      q.is_a?(String) ? q.split(/[[:space:]]+/).compact_blank : []
    end

    # API の外に出す項目。articles にカラムが増えても、ここに足さない限り外に出ない
    def article_json(article)
      article.as_json(only: %i[id title body member_id created_at updated_at]).merge("tag_names" => article.tag_names)
    end

    # 一覧で外に出す項目。本文の全体(body)の代わりに、抜粋(excerpt)を出す
    def article_summary_json(article)
      article.as_json(only: %i[id title member_id created_at updated_at]).merge("excerpt" => excerpt(article.body), "tag_names" => article.tag_names)
    end

    # 本文が EXCERPT_LENGTH 文字を超えるときだけ、先頭を切り出し、続きがあることを「…」で示す
    def excerpt(body)
      body.length > EXCERPT_LENGTH ? "#{body[0, EXCERPT_LENGTH]}…" : body
    end

    # 1以上の整数でなければ、1ページ目にする。
    # to_i は "2abc" を 2 と読むので使わない。基数の 10 がないと、"010" を8進数の 8 と読む
    def page_param
      page = Integer(params[:page], 10, exception: false)
      page && page >= 1 ? page : 1
    end

    def render_not_found
      render json: { error: "not_found" }, status: :not_found
    end
  end
end
