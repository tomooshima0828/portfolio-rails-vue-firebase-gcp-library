# 全体像(Architecture)

このプロジェクトの**今の**全体像を置く。仕様が変わったら、その変更と同じ PR で更新する。
フェーズと順番は [roadmap.md](roadmap.md)、使う技術と優先度は [README.md](../README.md) にある。

決まっていないことは書かない。各タスクの仕様書で決まった時点で追記する。

## 機能一覧

| 機能 | 内容 | データの置き場所 | 状態 |
|---|---|---|---|
| ログイン | Google アカウントでログインする。Rails は Firebase の ID トークンを検証して会員を特定する | Firebase Auth | Vue の Google ログインと Rails の検証(#8、#11) |
| 記事の投稿・編集・削除 | ログインした会員が、自分の記事を投稿・編集・削除する | Rails(PostgreSQL) | 投稿・編集・削除の API と画面(#10、#12、#55) |
| 記事の一覧・詳細 | 記事を一覧と詳細で表示する | Rails(PostgreSQL) | 一覧と詳細の API と画面。一覧は 20件ずつのページに分け、新しい順と古い順を切り替えられる(#10、#12、#62、#56、#80) |
| 検索 | 記事をキーワードで検索する | Rails(PostgreSQL) | 記事のタイトルと本文を、キーワードの部分一致で探す API と画面。タグの絞り込みと組み合わせられる(#58、[ADR 0011](adr/0011-search-articles-with-ilike.md))。3文字以上の語は、インデックスで速く探す(#61、[ADR 0012](adr/0012-article-indexes.md)) |
| タグ | 記事にタグを付け、タグで絞り込む | Rails(PostgreSQL) | 記事にタグを付ける API と画面。一覧を1つのタグで絞り込む(#57) |
| ブックマーク | 会員が記事をブックマークし、一覧で見る | Rails(PostgreSQL) | 記事をブックマークする・外す API と、詳細画面のボタン。ブックマークした記事の一覧の API と画面。一覧画面と詳細画面に、記事ごとのブックマークの数を出す(#59) |
| サムネイル画像 | 記事にサムネイル画像を付ける | Cloud Storage(Active Storage) | 未実装 |
| コメント・リアクション | 記事へのコメントとリアクションを、リアルタイムに反映する | Firestore | 未実装 |

データは原則 Rails(PostgreSQL)に置く。リアルタイムに反映したいコメントとリアクションだけを Firestore に置く。

## 構成

```
ブラウザ(Vue 3 SPA。Firebase Hosting から配信)
  ├─ Firebase Auth …… Google ログイン、ID トークンの発行
  ├─ Firestore ……… コメント・リアクション(セキュリティルールで保護)
  └─ /api ─→ Firebase Hosting ─→ Rails API(Cloud Run)
               ├─ ID トークンの検証
               ├─ Cloud SQL for PostgreSQL
               ├─ Cloud Storage(Active Storage)
               └─ Secret Manager
```

- 環境:Google Cloud / Firebase のプロジェクトを、開発用 `knowledge-library-dev` と本番用 `knowledge-library-prod` に分ける。料金がかかるのは本番用だけ([ADR 0005](adr/0005-separate-dev-prod-projects.md))
- 本番:Rails は Cloud Run のサービス `api`(東京)で、専用のサービスアカウント `api-runtime` の身分で動く。`RAILS_MASTER_KEY` は Secret Manager から受け取る。ID トークンを確かめるのに使う `FIREBASE_PROJECT_ID`(`knowledge-library-prod`)は、秘密ではないので、ふつうの環境変数で受け取る。作り方は [production-setup.md](production-setup.md)
- 本番の DB:Cloud SQL for PostgreSQL のインスタンス `db`(東京)。公開 IP を持つが、承認済みネットワークは空にし、Rails は Cloud Run の Cloud SQL 接続(Unix ソケット)を通って繋ぐ。DB のパスワードは Secret Manager の `db-password` から受け取る。表は、サービスと同じイメージで動く Cloud Run のジョブ `migrate` で作る([ADR 0006](adr/0006-run-migrations-with-cloud-run-jobs.md))。マシンは一番小さい `db-f1-micro`(PostgreSQL 17、SSD 10GB)。#31 の無料お試しの DB を、#49 で作り直した。使わない期間の扱いは [ADR 0007](adr/0007-cloud-sql-idle-periods.md)、仕組みの図は [notes/031-cloud-sql-connection.html](notes/031-cloud-sql-connection.html)
- 配信:Vue は Firebase Hosting(`https://knowledge-library-prod.web.app`)から配信する。ブラウザは `/api` へのリクエストも同じ URL に送り、Firebase Hosting が Cloud Run の `api` へ転送する。画面と API が同じオリジンになるので、本番でも CORS は要らない([ADR 0008](adr/0008-proxy-api-through-firebase-hosting.md))。設定はリポジトリ直下の `firebase.json`、仕組みの図は [notes/032-vue-firebase-hosting.html](notes/032-vue-firebase-hosting.html)
- CI:PR の作成・更新と main への push のたびに、GitHub Actions が RSpec、RuboCop、Brakeman、bundler-audit、Vitest、vue-tsc を実行する。main の Ruleset で、その成功をマージの条件にしている([ADR 0003](adr/0003-ci-environment.md))
- デプロイ(Rails):main の CI が成功すると、GitHub Actions の `deploy.yml` が、ランナーでイメージをビルドして Artifact Registry に保存し、ジョブ `migrate` を実行してから、サービス `api` のイメージを替える。GitHub Actions は Workload Identity 連携でサービスアカウント `deployer` の権限を借用し、鍵ファイルは使わない([ADR 0009](adr/0009-deploy-with-workload-identity-federation.md))。手作業の手順は [production-setup.md](production-setup.md) の 3 章と 4 章に残す
- デプロイ(Vue):同じジョブの中で、Rails の後に `npm run build` を実行し、Firebase CLI で Firebase Hosting にデプロイする。設定値は GitHub の Environment `production` の Variables から読む。準備と、前のバージョンに戻す手順は [production-setup.md](production-setup.md) の 5 章
- 監視:Cloud Monitoring の稼働時間チェックが、6か所から5分ごとに本番の `/api/articles` を呼び出す。Firebase Hosting、Cloud Run、Cloud SQL のどれかが停止して失敗が続くと、アラート ポリシーがオーナーにメールを送る。設定と確認の結果は [production-setup.md](production-setup.md) の 9 章
- ローカル環境:Rails、Vue(Vite の開発サーバー)、PostgreSQL を Docker Compose で動かす([ADR 0002](adr/0002-local-dev-on-docker.md))。Vue から Rails へのリクエストは、Vite の開発サーバーが `/api` を転送する。Firebase Auth は、開発用の本物のプロジェクトを使う([ADR 0004](adr/0004-local-firebase-auth.md))。Emulator Suite は、Firestore を使うフェーズ5で使う

ディレクトリ構成は [README.md](../README.md) の「ディレクトリ構成」にある。

## 画面

各タスクの仕様書で決まった時点で追記する。

| 画面 | 内容 | 仕様書 |
|---|---|---|
| 記事の一覧(`/`、`/?page=N`、`/?tag=名前`、`/?q=語`、`/?sort=asc`、`/?page=N&tag=名前&q=語&sort=asc`) | すべての会員の記事を、新しい順に、1ページ 20件ずつ表示する。記事の上の「新しい順」「古い順」で並び順を切り替えられ、切り替えると、タグとキーワードを保ったまま1ページ目に移る。本文の代わりに、本文の先頭 100文字の抜粋を表示する。記事ごとのタグを、そのタグで絞り込んだ一覧へのリンクとして表示する。「N / 全ページ数 ページ」と「前へ」「次へ」のリンクを出し、ページを移ると画面の先頭から表示する。記事のないページでは「このページには記事がありません」と、1ページ目へのリンクを出す。キーワードの欄と「検索」ボタンを出し、検索すると、タグと並び順を保ったまま、キーワードで絞り込んだ一覧の1ページ目に移る。タグで絞り込んでいるときは「タグで絞り込み中:名前」と「タグを外す」のリンクを、キーワードで絞り込んでいるときは「検索:語」と「検索を外す」のリンクを出す(それぞれ、その条件だけを外す)。「前へ」「次へ」と1ページ目へのリンクは、タグとキーワードと並び順を保つ。記事のタグのリンクは、並び順だけを保つ。条件に合う記事がなければ「条件に合う記事はありません」と表示する。ログインは不要。ログイン中は、投稿画面へのリンクを出す。記事のタイトルから、詳細画面に移れる。記事ごとに、ブックマークの数を、しおりのアイコンと数で表示する | [#12](specs/012-articles-ui.md)、[#62](specs/062-article-detail.md)、[#56](specs/056-paginate-articles.md)、[#57](specs/057-article-tags.md)、[#58](specs/058-search-articles.md)、[#59](specs/059-bookmark-articles.md)、[#80](specs/080-sort-articles.md) |
| 記事の投稿(`/articles/new`) | タイトルと本文と、カンマ区切りのタグ(「、」「,」も区切りとして扱う)を入れて、記事を投稿する。「キャンセル」で、投稿せずに一覧に移る。ログインが必要で、未ログインなら一覧に移す | [#12](specs/012-articles-ui.md)、[#57](specs/057-article-tags.md) |
| 記事の詳細(`/articles/:id`) | タイトル、本文(改行はそのまま)、投稿日時と、タグ(そのタグで絞り込んだ一覧へのリンク)を表示する。ログインは不要。記事がなければ「記事が見つかりません」と表示する。自分の記事のときだけ、編集画面へのリンクと削除のボタンを出す。削除は確認のダイアログで OK を選んでから行い、一覧に移る。ブックマークの数を、しおりのアイコンと数で表示する。ログイン中は「ブックマークする」か「ブックマークを外す」のボタンを出し、押すと数とボタンを更新する。付け外しに失敗したら「ブックマークを変更できませんでした」と表示する | [#62](specs/062-article-detail.md)、[#55](specs/055-edit-delete-article.md)、[#57](specs/057-article-tags.md)、[#59](specs/059-bookmark-articles.md) |
| 記事の編集(`/articles/:id/edit`) | 今のタイトルと本文と、今のタグを「, 」でつないで入れたフォームで、自分の記事を更新し、詳細画面に移る。ログインが必要で、未ログインなら一覧に移す。記事がない場合、他人の記事の場合は、フォームを出さない | [#55](specs/055-edit-delete-article.md)、[#57](specs/057-article-tags.md) |
| ブックマークした記事の一覧(`/bookmarks`、`/bookmarks?page=N`) | ログインしている会員がブックマークした記事を、ブックマークした新しい順に、1ページ 20件ずつ表示する。記事ごとに、タイトル(詳細画面へのリンク)、抜粋、投稿日時、タグ(そのタグで絞り込んだ一覧へのリンク)、ブックマークの数を表示する。「N / 全ページ数 ページ」と「前へ」「次へ」のリンクを出す。記事のないページでは「このページには記事がありません」と、1ページ目へのリンクを出す。ブックマークがなければ「ブックマークした記事はまだありません」と表示する。ログインが必要で、未ログインなら一覧に移す | [#59](specs/059-bookmark-articles.md) |

全画面の上に、サービス名「Knowledge Library」(絞り込みのない一覧へのリンク)と、ログイン・ログアウトのボタンを置く(#74)。スクロールしても、画面の上に固定する。ログイン中は、ブックマークした記事の一覧への「ブックマーク」リンクも置く(#59)。その一覧を開いている間は、記事の一覧への「一覧に戻る」リンクに変える。Vite の開発サーバーで動いているときだけ、「Development」と表示する(#62)。ログインが必要な画面は、Vue Router のガードで守る。

配色はダークモードだけにする。全画面に共通のスタイル(色、幅、余白、カード、フォーム、ボタン)は `web/src/assets/main.css` に置き、1つの画面や部品だけのスタイルは、その `.vue` の `<style scoped>` に書く。アイコンは、`web/src/components/` の部品(`BookmarkIcon.vue`、`PlusIcon.vue`)を使う([#74](specs/074-screen-styles.md))。

## API

Rails API のエンドポイント。ログインが必要なものは、`Authorization: Bearer <Firebase の ID トークン>` を付けて呼ぶ。トークンがない、または確かめられない場合は、401 と `{ "error": "unauthorized" }` を返す。

記事を返す API は、どれも、記事のタグの名前を名前の順に並べた配列 `tag_names` と、ブックマークの数 `bookmarks_count` を含める(タグがなければ空の配列)。

| メソッドとパス | 内容 | ログイン | 仕様書 |
|---|---|---|---|
| `GET /api/me` | ログインしている会員の `id` と `firebase_uid` を返す。初めての uid なら会員を作る | 必要 | [#8](specs/008-verify-id-token.md) |
| `GET /api/articles` | すべての会員の記事を新しい順に並べ、`page` で指定したページの 20件を返す。記事は、`body` の代わりに、本文の先頭 100文字の抜粋 `excerpt` を持つ。ページの情報 `meta`(`page`、`per_page`、`total_count`、`total_pages`)も返す。`page` が1以上の整数でなければ、1ページ目を返す。`tag` を指定したときは、前後の空白を取り小文字にそろえた名前のタグが付いた記事だけを返し、ページ分けと `meta` も絞り込んだ記事で数える。そのタグがない、または付いた記事がなければ、空の `articles` を返す。`tag` が空なら絞り込まない。`q` を指定したときは、空白(半角・全角)で区切った語をすべて、タイトルか本文に含む記事だけを返す(英字の大文字と小文字を区別しない)。`tag` と `q` の両方を指定したときは、両方を満たす記事を返す。`q` が空か空白だけなら絞り込まない。`sort` が `asc` なら古い順に並べ、それ以外の値なら新しい順に並べる | 不要 | [#10](specs/010-articles-api.md)、[#56](specs/056-paginate-articles.md)、[#57](specs/057-article-tags.md)、[#58](specs/058-search-articles.md)、[#80](specs/080-sort-articles.md) |
| `GET /api/articles/:id` | 指定した ID の記事を返す。なければ 404 と `{ "error": "not_found" }` を返す | 不要 | [#62](specs/062-article-detail.md) |
| `POST /api/articles` | ログインしている会員の記事として、記事を作る。`tag_names` を受け取ったときは、その名前のタグを付ける(ないタグは作る)。タグは 5個まで、1つ 20文字までで、超えたら 422 と `tag_names` のエラーを返す | 必要 | [#10](specs/010-articles-api.md)、[#57](specs/057-article-tags.md) |
| `PATCH /api/articles/:id` | ログインしている会員の記事を更新する。`tag_names` を受け取ったときは、そのタグに付け替える(受け取らなければ、今のタグを変えない)。タグの上限は `POST` と同じ。他人の記事、またはない記事なら 404 を返す | 必要 | [#55](specs/055-edit-delete-article.md)、[#57](specs/057-article-tags.md) |
| `DELETE /api/articles/:id` | ログインしている会員の記事を削除し、204 を返す。他人の記事、またはない記事なら 404 を返す | 必要 | [#55](specs/055-edit-delete-article.md) |
| `GET /api/bookmarks` | ログインしている会員がブックマークした記事を、ブックマークした新しい順に並べ、`page` で指定したページの 20件を返す。形は `GET /api/articles` と同じ(`excerpt` と `meta`) | 必要 | [#59](specs/059-bookmark-articles.md) |
| `GET /api/articles/:id/bookmark` | ログインしている会員がその記事をブックマークしていれば 204(body なし)を、していない、または記事がなければ 404 と `{ "error": "not_found" }` を返す | 必要 | [#59](specs/059-bookmark-articles.md) |
| `POST /api/articles/:id/bookmark` | ログインしている会員のブックマークを作り、201 と、その記事の `bookmarks_count` を返す。すでにブックマークしていれば、作らずに 200 と `bookmarks_count` を返す。記事がなければ 404 を返す | 必要 | [#59](specs/059-bookmark-articles.md) |
| `DELETE /api/articles/:id/bookmark` | ログインしている会員のブックマークを削除し、200 と、その記事の `bookmarks_count` を返す。ブックマークがなくても 200 を返す。記事がなければ 404 を返す | 必要 | [#59](specs/059-bookmark-articles.md) |

## データモデル

Rails(PostgreSQL)のテーブル。テーブルどうしの関連の全体像(予定のテーブルを含む)は、[notes/erd.md](notes/erd.md) の ERD にある。

### members

会員。Firebase の uid だけを持ち、名前やメールアドレスは持たない。

| カラム | 型 | 制約 |
|---|---|---|
| `id` | bigint | 主キー |
| `firebase_uid` | string | 必須、一意 |
| `created_at`、`updated_at` | datetime | 必須 |

### articles

記事。会員が書いたタイトルと本文を持つ。

| カラム | 型 | 制約 |
|---|---|---|
| `id` | bigint | 主キー |
| `member_id` | bigint | 必須、`members` への外部キー、インデックス |
| `title` | string | 必須。100文字まで(モデルのバリデーション) |
| `body` | text | 必須 |
| `bookmarks_count` | integer | 必須、既定値 0。ブックマークの数(`Bookmark` の counter cache) |
| `created_at`、`updated_at` | datetime | 必須 |

一覧と検索のために、次の2つのインデックスを付ける(#61、[ADR 0012](adr/0012-article-indexes.md))。

- (`created_at`, `id`):記事を新しい順か古い順に並べて、ページの 20件を取る
- `title` と `body`(拡張 pg_trgm の GIN):3文字以上の語を、タイトルと本文から探す。2文字以下の語では使われない

関連:会員(`members`)1人が、記事(`articles`)を複数持つ。

### tags

タグ。名前だけを持つ。名前は、保存と検索の前に、前後の空白を取り、英字を小文字にそろえる(`Tag` の `normalizes`)。記事からタグを外しても、タグの行は残す。

| カラム | 型 | 制約 |
|---|---|---|
| `id` | bigint | 主キー |
| `name` | string | 必須、一意のインデックス。20文字まで(モデルのバリデーション) |
| `created_at`、`updated_at` | datetime | 必須 |

### article_tags

記事とタグのつながり。記事を削除すると、その記事のつながりの行も削除する。

| カラム | 型 | 制約 |
|---|---|---|
| `id` | bigint | 主キー |
| `article_id` | bigint | 必須、`articles` への外部キー |
| `tag_id` | bigint | 必須、`tags` への外部キー、インデックス |
| `created_at`、`updated_at` | datetime | 必須 |

(`article_id`, `tag_id`)に一意のインデックスを付け、同じ記事に同じタグを二重に付けない。

関連:記事(`articles`)とタグ(`tags`)は多対多で、`article_tags` が間をつなぐ。記事1件に付けられるタグは 5個まで(`Article` のバリデーション)。

### bookmarks

会員が記事をブックマークしたこと。記事を削除すると、その記事のブックマークの行も削除する。

| カラム | 型 | 制約 |
|---|---|---|
| `id` | bigint | 主キー |
| `member_id` | bigint | 必須、`members` への外部キー |
| `article_id` | bigint | 必須、`articles` への外部キー、インデックス |
| `created_at`、`updated_at` | datetime | 必須 |

(`member_id`, `article_id`)に一意のインデックスを付け、同じ会員が同じ記事を二重にブックマークしない。

関連:会員(`members`)と記事(`articles`)は、ブックマークについて多対多で、`bookmarks` が間をつなぐ。`Member` は、ブックマークした記事を `bookmarked_articles` で取れる。
