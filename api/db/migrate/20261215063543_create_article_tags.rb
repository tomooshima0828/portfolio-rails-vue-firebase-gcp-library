class CreateArticleTags < ActiveRecord::Migration[8.1]
  def change
    create_table :article_tags do |t|
      # article_id だけのインデックスは作らない。下の (article_id, tag_id) のインデックスが、article_id での検索にも使えるため
      t.references :article, null: false, foreign_key: true, index: false
      t.references :tag, null: false, foreign_key: true

      t.timestamps
    end
    # 同じ記事に同じタグを二重に付けない
    add_index :article_tags, [ :article_id, :tag_id ], unique: true
  end
end
