class AddCreatedAtIdIndexToArticles < ActiveRecord::Migration[8.1]
  def change
    # 記事の一覧の並び順(created_at DESC, id DESC)を、全件を並べ替えずに読むためのインデックス。
    # 昇順のインデックスを後ろから読むと、DESC, DESC の順になる。計測は docs/measurements/061-articles-index.md
    add_index :articles, [ :created_at, :id ]
  end
end
