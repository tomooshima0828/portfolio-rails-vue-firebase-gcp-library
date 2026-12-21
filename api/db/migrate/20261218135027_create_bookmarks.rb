class CreateBookmarks < ActiveRecord::Migration[8.1]
  def change
    create_table :bookmarks do |t|
      # member_id だけのインデックスは作らない。下の (member_id, article_id) のインデックスが、member_id での検索にも使えるため
      t.references :member, null: false, foreign_key: true, index: false
      # article_id のインデックスは、記事を削除するときに、その記事のブックマークを探すのに使う
      t.references :article, null: false, foreign_key: true

      t.timestamps
    end
    # 同じ会員が同じ記事を二重にブックマークしない
    add_index :bookmarks, [ :member_id, :article_id ], unique: true
  end
end
