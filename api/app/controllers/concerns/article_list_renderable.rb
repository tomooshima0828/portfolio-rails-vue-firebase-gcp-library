# 記事の一覧を、ページに分けて JSON で返す。記事の一覧の API と、ブックマークの一覧の API で使う。
# 並べ替えの順は API ごとに違うので、呼ぶ側が並べ替えた記事を渡す
module ArticleListRenderable
  extend ActiveSupport::Concern

  # 一覧の1ページに返す記事の件数
  PER_PAGE = 20
  # 一覧で返す、本文の抜粋の文字数
  EXCERPT_LENGTH = 100

  private

  # 並べ替えた記事を受け取り、page で指定したページの記事と、ページの情報を返す
  def render_article_list(articles)
    page = page_param
    total_count = articles.count
    total_pages = total_count.ceildiv(PER_PAGE) # ceildiv は、割り算をして、余りがあれば切り上げるメソッド
    # 最後のページより後なら、記事を探す SQL は実行しない。
    # 非常に大きい page では、OFFSET が DB の整数(bigint)の上限を超えてエラーになるため
    # includes は、記事ごとにタグを読む SQL を実行せず、ページの記事のタグをまとめて読む(N+1 を防ぐ)
    page_articles =
      if page <= total_pages
        articles.includes(:tags).limit(PER_PAGE).offset((page - 1) * PER_PAGE)
      else
        []
      end

    render json: {
      articles: page_articles.map { |article| article_summary_json(article) },
      meta: { page:, per_page: PER_PAGE, total_count:, total_pages: }
    }
  end

  # 一覧で外に出す項目。本文の全体(body)の代わりに、抜粋(excerpt)を出す
  def article_summary_json(article)
    article.as_json(only: %i[id title member_id created_at updated_at bookmarks_count]).merge("excerpt" => excerpt(article.body), "tag_names" => article.tag_names)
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
end
