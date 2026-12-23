# サンプルの会員と記事。すべてのデータを消し、開発の日記(db/seeds/development_log.yml)を、上から順に記事として作り直す。
# 記事を増やすときは、日記のファイルの末尾に書き足す。このファイルは変えなくてよい。
# ローカルは bin/rails db:seed、本番は Cloud Run のジョブ migrate を引数を差し替えて実行する(docs/production-setup.md)。
# テスト用の DB には入れない(config/database.yml の test の seeds: false)。

# 本番には、サイトを見た人が書いた記事やブックマークがあるかもしれないので、間違って消さないように止める
if Rails.env.production? && ENV["ALLOW_SEED_IN_PRODUCTION"] != "1"
  abort "db:seed は、会員、記事、タグ、ブックマークをすべて消して作り直します。本番で実行するときは、環境変数 ALLOW_SEED_IN_PRODUCTION=1 を付けてください"
end

# テストで2回読み込んでも「すでに定義されている」と警告が出ないように、定数ではなくローカル変数にする
entries = YAML.safe_load_file(
  Rails.root.join("db/seeds/development_log.yml"),
  permitted_classes: [ Date ],
  symbolize_names: true
)

# 途中でエラーが起きたら、消したデータも元に戻るように、消す処理と作る処理を1つのトランザクションに入れる
ActiveRecord::Base.transaction do
  # RESTART IDENTITY は、次に付ける ID を1に戻す。delete_all では、ID が前の続きの番号になる
  ActiveRecord::Base.connection.execute(
    "TRUNCATE article_tags, bookmarks, articles, tags, members RESTART IDENTITY"
  )

  # Firebase が発行する uid ではないので、この会員としてログインすることはできない
  member = Member.create!(firebase_uid: "sample-member")

  # タイトルの先頭に、日記に書いた順の番号を付ける(1件目 → "1. 仕様書を先に…")。
  # 投稿日時は、その日の1件目を日本時間の 9:00 とし、同じ日の記事は1分ずつ後にする
  #   2026-10-08 の1件目 → 10/8 9:00、2件目 → 10/8 9:01
  entries.each.with_index(1).group_by { |entry, _number| entry[:date] }.each do |date, same_day_entries|
    same_day_entries.each_with_index do |(entry, number), i|
      member.articles.create!(
        title: "#{number}. #{entry[:title]}",
        body: entry[:body],
        tag_names: entry[:tags],
        created_at: date.in_time_zone("Asia/Tokyo").change(hour: 9) + i.minutes
      )
    end
  end
end
