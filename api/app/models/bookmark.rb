class Bookmark < ApplicationRecord
  belongs_to :member
  # ブックマークを作るたびに、記事の bookmarks_count を1増やし、消すたびに1減らす(counter cache)。
  # 同じ会員が同じ記事を二重にブックマークしないことは、DB の一意のインデックスが守る
  belongs_to :article, counter_cache: true
end
