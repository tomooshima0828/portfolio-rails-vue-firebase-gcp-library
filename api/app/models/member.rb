class Member < ApplicationRecord
  has_many :articles
  has_many :bookmarks
  # 会員がブックマークした記事。bookmarks を通して articles を読む。
  # 関連の名前(bookmarked_articles)からはモデルが分からないので、source で Bookmark の article を指す
  has_many :bookmarked_articles, through: :bookmarks, source: :article
end
