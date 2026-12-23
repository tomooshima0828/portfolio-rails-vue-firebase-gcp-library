class AddTrigramIndexToArticles < ActiveRecord::Migration[8.1]
  def change
    # 記事の検索(title と body の ILIKE '%語%')で、全行を読まずに合う記事を探すためのインデックス。
    # pg_trgm は文章を3文字の組に分けて探すので、2文字以下の語では効かない。計測は docs/measurements/061-articles-index.md
    enable_extension "pg_trgm"
    add_index :articles, [ :title, :body ], using: :gin, opclass: :gin_trgm_ops
  end
end
