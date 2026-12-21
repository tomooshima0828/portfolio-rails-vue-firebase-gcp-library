# サンプルの会員と記事。ローカルと本番で一覧のページ分けを確かめ、本番ではポートフォリオを見る人が読む記事として残す。
# ローカルは bin/rails db:seed、本番は Cloud Run のジョブ migrate を引数を差し替えて実行する(docs/production-setup.md)。
# テスト用の DB には入れない(config/database.yml の test の seeds: false)。
#
# 何度実行しても増えないように、なければ作る(find_or_create_by!)。すでにある記事の中身は書き換えない。
# 記事のタグだけは、実行するたびに、ここに書いたタグにそろえる。

# Firebase が発行する uid ではないので、この会員としてログインすることはできない
member = Member.find_or_create_by!(firebase_uid: "sample-member")

# 新しい順に並べる。先頭の記事を、seed を実行した日の1日前の投稿にし、後ろほど1日ずつ古くする。
# テストで2回読み込んでも「すでに定義されている」と警告が出ないように、定数ではなくローカル変数にする
articles = [
  {
    title: "Rails の N+1 クエリを Bullet で見つける",
    body: "一覧画面で、関連するデータを記事ごとに読み込むと、記事の数だけ SQL が発行されます。これが N+1 クエリです。開発環境に Bullet を入れると、N+1 が起きたときに、ログや画面で知らせてくれます。見つけたら、includes で関連をまとめて読み込みます。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "includes、preload、eager_load の違い",
    body: "preload は、関連を別の SQL で読み込みます。eager_load は、JOIN で1本の SQL にまとめます。includes は、関連のテーブルを条件に使うかどうかで、どちらかを自動で選びます。迷ったら includes から始め、発行される SQL をログで確かめます。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "ActiveRecord のメソッドチェーンは、つなぐ順番を問わない",
    body: "where、order、limit は、つなぐ順番を変えても同じ SQL になります。条件を書き留めておき、データを使うときに1本の SQL に組み立てるためです。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "find_or_create_by! で、何度実行しても同じ結果にする",
    body: "条件に合うレコードがあれば返し、なければ作ります。ブロックの中は、作るときだけ実行されます。seed やデータの移行のように、2回実行しても結果が変わってほしくない処理に向いています。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "rescue_from で、例外を決まった形の JSON にする",
    body: "コントローラーに rescue_from を書くと、ActiveRecord::RecordNotFound などの例外を受けて、決まった形のエラーを返せます。API を使う側は、エラーの形を1つ覚えるだけで済みます。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "Rails 8 の params.expect で、受け取る項目を決める",
    body: "送られてきたパラメーターをそのまま保存に使うと、変えてほしくない項目まで書き換えられてしまいます。params.expect で、受け取る項目を明示します。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "マイグレーションは、ロールバックできることも確かめる",
    body: "新しいマイグレーションを書いたら、db:migrate の後に db:rollback も実行し、元に戻せることを確かめます。戻せないマイグレーションは、本番で問題が起きたときの逃げ道をなくします。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "request spec で、API を外から確かめる",
    body: "request spec は、HTTP のリクエストを送り、ステータスと JSON を確かめるテストです。コントローラーの中の作りに依存しないので、作りを直しても、テストを書き直さずに済みます。",
    tag_names: [ "backend", "rails", "test" ]
  },
  {
    title: "RSpec の let と let! の違い",
    body: "let は、初めて呼ばれたときに値を作ります。let! は、各テストの前に必ず作ります。テストの本文で呼ぶ前に、DB にデータが入っている必要があるときは、let! を使います。",
    tag_names: [ "backend", "rails", "test" ]
  },
  {
    title: "RuboCop で書き方をそろえる",
    body: "Rails 8 で作ったアプリには、rubocop-rails-omakase が入っています。CI で RuboCop を実行すると、書き方の違いを、レビューで指摘し合わずに済みます。",
    tag_names: [ "backend", "rails" ]
  },
  {
    title: "Brakeman で、Rails の危険な書き方を見つける",
    body: "Brakeman は、コードを実行せずに読み、SQL インジェクションや XSS につながる書き方を見つけます。CI に入れておくと、マージする前に気づけます。",
    tag_names: [ "backend", "rails", "セキュリティ" ]
  },
  {
    title: "bundler-audit で、gem の脆弱性を確かめる",
    body: "bundler-audit は、Gemfile.lock に書かれた gem に、知られている脆弱性がないかを調べます。見つかったら、bundle update --conservative で、その gem だけを上げます。",
    tag_names: [ "backend", "rails", "セキュリティ" ]
  },
  {
    title: "Vue 3 の script setup で書く",
    body: "script setup では、変数や関数を return しなくても、テンプレートから使えます。受け取る props の型も、defineProps で TypeScript の型として書けます。",
    tag_names: [ "frontend", "vue" ]
  },
  {
    title: "ref と shallowRef の使い分け",
    body: "ref は、中のオブジェクトの深いところまで、変化を見張ります。API から受け取った配列を丸ごと入れ替えるだけなら、shallowRef で足ります。",
    tag_names: [ "frontend", "vue" ]
  },
  {
    title: "watch の immediate で、初回にも実行する",
    body: "watch は、見張る値が変わったときに処理を実行します。immediate: true を付けると、画面が出たときにも1回実行するので、onMounted に同じ処理を書かずに済みます。",
    tag_names: [ "frontend", "vue" ]
  },
  {
    title: "Vue Router の props で、URL の値を画面に渡す",
    body: "ルートの登録に props を書くと、URL の :id やクエリ文字列を、画面の props として受け取れます。画面が URL を直接読まないので、テストでは props を渡すだけで済みます。",
    tag_names: [ "frontend", "vue" ]
  },
  {
    title: "v-html を使わずに、本文の改行を表示する",
    body: "改行を表示するために v-html で HTML を埋め込むと、書いた人が仕込んだスクリプトが、読んだ人のブラウザで動く危険(XSS)があります。CSS の white-space: pre-wrap なら、文字のまま改行を表示できます。",
    tag_names: [ "frontend", "vue", "セキュリティ" ]
  },
  {
    title: "Pinia で、ログイン状態を画面どうしで共有する",
    body: "複数の画面で使うログイン状態は、Pinia のストアに置きます。どの画面からも同じ値を読めて、ログアウトしたときも、すべての画面の表示が一度に切り替わります。",
    tag_names: [ "frontend", "vue" ]
  },
  {
    title: "Vitest と Vue Test Utils でコンポーネントを確かめる",
    body: "コンポーネントを mount して、表示された文字やリンクの行き先を確かめます。API を呼ぶ関数は、vi.mock で偽物に差し替えます。",
    tag_names: [ "frontend", "vue", "test" ]
  },
  {
    title: "vue-tsc で、テンプレートの型も確かめる",
    body: "tsc は .vue ファイルを読めません。vue-tsc を使うと、テンプレートの中の式も含めて、型を確かめられます。",
    tag_names: [ "frontend", "vue", "typescript" ]
  },
  {
    title: "TypeScript の Omit を API の型に使うときの注意",
    body: "Omit<型, '項目名'> は、ある型から項目を除いた型を作ります。元の型に項目が増えると、作った型にも自動で増えます。API が項目を列挙して返す場合は、型も列挙するほうが、実際のレスポンスと食い違いにくくなります。",
    tag_names: [ "frontend", "typescript" ]
  },
  {
    title: "TypeScript の as は、実行時に形を確かめない",
    body: "response.json() as Article と書いても、実行時に形が確かめられるわけではありません。TypeScript に、そう扱うように伝えるだけです。",
    tag_names: [ "frontend", "typescript" ]
  },
  {
    title: "Firebase Authentication で Google ログインを作る",
    body: "signInWithPopup に GoogleAuthProvider を渡すと、Google のログインのポップアップが開きます。パスワードを自分のサービスで保存しなくて済むので、漏えいの心配が減ります。",
    tag_names: [ "frontend", "firebase" ]
  },
  {
    title: "Firebase の ID トークンを、サーバーで検証する",
    body: "ログインで得た ID トークンを、API のリクエストの Authorization header に付けて送ります。サーバーは、Google の公開鍵で署名を確かめ、有効期限や発行元も確認してから、会員として扱います。",
    tag_names: [ "backend", "firebase", "セキュリティ" ]
  },
  {
    title: "authStateReady で、ログイン状態の読み込みを待つ",
    body: "ページを開き直した直後は、Firebase の SDK が、保存したログイン状態をまだ読み込んでいません。auth.authStateReady() を待ってから currentUser を見ると、ログインしているのに未ログインと判断する誤りを防げます。",
    tag_names: [ "frontend", "firebase" ]
  },
  {
    title: "Cloud Firestore には JOIN がない",
    body: "Firestore には、RDB の JOIN にあたる機能がありません。画面で一緒に表示するデータは、あらかじめ1つのドキュメントに写しておく(非正規化する)のが一般的です。",
    tag_names: [ "backend", "firebase" ]
  },
  {
    title: "Firebase Hosting から Cloud Run に API を転送する",
    body: "firebase.json の rewrites で、/api/** へのリクエストを Cloud Run のサービスに転送できます。画面と API が同じドメインになるので、CORS の設定がいらなくなります。",
    tag_names: [ "infra", "firebase" ]
  },
  {
    title: "Cloud Run の最大インスタンス数と、DB の接続数",
    body: "Cloud Run は、リクエストが増えるとインスタンスを自動で増やします。DB の最大接続数を超えないように、インスタンスの最大数と、1台あたりの接続数から、上限を決めておきます。",
    tag_names: [ "infra", "backend", "gcp" ]
  },
  {
    title: "Cloud Run のジョブで、マイグレーションを1回だけ流す",
    body: "サービスの起動のたびにマイグレーションを流すと、複数のインスタンスが同時に流して、ぶつかる恐れがあります。Cloud Run のジョブなら、デプロイの前に1回だけ実行できます。",
    tag_names: [ "infra", "backend", "gcp" ]
  },
  {
    title: "Secret Manager に、秘密の値を置く",
    body: "パスワードや鍵は、イメージや設定ファイルに書かず、Secret Manager に置きます。Cloud Run には、その値を読む権限だけを付けたサービスアカウントで渡します。",
    tag_names: [ "infra", "gcp", "セキュリティ" ]
  },
  {
    title: "Workload Identity 連携で、鍵ファイルなしでデプロイする",
    body: "GitHub Actions からデプロイするとき、サービスアカウントの鍵ファイルを使うと、漏れたときの影響が大きくなります。Workload Identity 連携なら、GitHub が発行するトークンで、一時的に権限を借りられます。",
    tag_names: [ "infra", "gcp", "セキュリティ" ]
  },
  {
    title: "予算アラートは、使いすぎを止めない",
    body: "Google Cloud の予算アラートは、請求額が設定した割合に達したときに、メールで知らせます。自動で止まるわけではないので、知らせを受けたら、自分で確かめます。",
    tag_names: [ "infra", "gcp" ]
  },
  {
    title: "Cloud SQL は、止めている間もディスクの料金がかかる",
    body: "Cloud SQL のインスタンスを止めると、CPU とメモリの料金はかかりません。ただし、ディスクと IP アドレスの料金は、止めている間もかかり続けます。",
    tag_names: [ "infra", "gcp" ]
  },
  {
    title: "Cloud Logging に、構造化ログを出す",
    body: "ログを1行の JSON で標準出力に出すと、Cloud Logging が項目ごとに読み取ります。重大度(severity)を付けておくと、エラーのログだけを絞り込めます。",
    tag_names: [ "infra", "gcp" ]
  },
  {
    title: "PostgreSQL のインデックスは、並べ替えにも効く",
    body: "ORDER BY に使う列にインデックスがあると、全件を読んで並べ替える処理を省けることがあります。効いているかは、EXPLAIN で実行計画を見て確かめます。",
    tag_names: [ "backend", "postgresql" ]
  },
  {
    title: "OFFSET のページ分けは、深いページほど遅くなる",
    body: "LIMIT と OFFSET でページに分けると、データベースは、読み飛ばす行も実際に読んでいます。ページが深くなるほど遅くなるので、件数が多いときは、キーセット方式も検討します。",
    tag_names: [ "backend", "postgresql" ]
  },
  {
    title: "COUNT(*) は、件数が多いと重くなる",
    body: "全件数を数える COUNT(*) は、テーブルの行を数えるので、件数が増えるほど時間がかかります。",
    tag_names: [ "backend", "postgresql" ]
  },
  {
    title: "作成日時が同じ行の、並び順を決める",
    body: "作成日時だけで並べると、同じ日時の行の順番が、実行のたびに変わることがあります。ORDER BY created_at DESC, id DESC のように、最後に一意な列を足すと、順番が決まります。",
    tag_names: [ "backend", "postgresql" ]
  },
  {
    title: "bigint の上限を超える値に気をつける",
    body: "PostgreSQL の bigint が扱える最大値は、9,223,372,036,854,775,807 です。利用者が入れた数をそのまま OFFSET などに使うと、上限を超えてエラーになることがあります。",
    tag_names: [ "backend", "postgresql" ]
  },
  {
    title: "GitHub Flow で、PR を小さく出す",
    body: "main から機能ごとにブランチを作り、PR でレビューしてからマージします。PR を小さく保つと、レビューする人が一度に読み切れます。",
    tag_names: [ "開発の進め方", "github" ]
  },
  {
    title: "ブランチ保護で、main を守る",
    body: "main への直接の push を禁止し、CI の成功を必須にすると、テストが通らない変更が main に入りません。一人で開発していても、手順の抜けを防げます。",
    tag_names: [ "開発の進め方", "github" ]
  },
  {
    title: "Issue には、仕様書へのリンクだけを置く",
    body: "仕様の中身を Issue と文書の両方に書くと、片方だけが古くなります。中身は仕様書に書き、Issue にはリンクだけを置きます。",
    tag_names: [ "開発の進め方", "github" ]
  },
  {
    title: "ADR で、設計の判断を残す",
    body: "ADR は、1つの判断を1つのファイルに、背景、選択肢、決定、理由の順で書く記録です。後から「なぜこうしたのか」を聞かれたときに、答えられます。",
    tag_names: [ "開発の進め方", "設計" ]
  },
  {
    title: "Docker Compose で、開発環境をそろえる",
    body: "Rails、PostgreSQL、Vite の開発サーバーを Docker Compose で動かすと、手元の Mac に入れるものが減ります。誰が動かしても、同じバージョンで動きます。",
    tag_names: [ "infra", "docker" ]
  },
  {
    title: "AI に渡さない情報を、先に決めておく",
    body: "開発に AI を使うときは、鍵、.env、本番のデータなど、渡さない情報を先に決めます。ルールに加えて、ツールの設定でも読めないようにしておくと、うっかり渡すことを防げます。",
    tag_names: [ "開発の進め方", "ai", "セキュリティ" ]
  }
]

articles.each_with_index do |attributes, i|
  article = member.articles.find_or_create_by!(title: attributes[:title]) do |new_article|
    new_article.body = attributes[:body]
    new_article.created_at = (i + 1).days.ago
  end
  # タグは、実行するたびに、ここに書いたタグにそろえる。タグのない記事(本番の Issue #56 の記事)にも付けるため
  article.update!(tag_names: attributes[:tag_names])
end
