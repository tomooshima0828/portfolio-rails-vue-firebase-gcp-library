class CreateTags < ActiveRecord::Migration[8.1]
  def change
    create_table :tags do |t|
      t.string :name, null: false

      t.timestamps
    end
    # 同じ名前のタグを2つ作らない。モデルを通らない書き込みや、同時に届いたリクエストでも、DB が重複を止める
    add_index :tags, :name, unique: true
  end
end
