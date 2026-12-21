class AddBookmarksCountToArticles < ActiveRecord::Migration[8.1]
  def change
    # 記事ごとのブックマークの数(counter cache)。Bookmark を作るたびに、Rails が1増やし、消すたびに1減らす。
    # すでにある記事には、既定値の 0 が入る。このタスクより前に、ブックマークは1件もないため、0 が正しい数になる
    add_column :articles, :bookmarks_count, :integer, null: false, default: 0
  end
end
