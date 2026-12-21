# 記事をブックマークし、一覧で見る

Issue: #59

## 目的

会員は、あとで読み返したい記事を見つけても、今はその記事に印を付けておく方法がない。記事をブックマークできるようにし、自分のブックマークを一覧で見られるようにする。あわせて、記事ごとのブックマークの数を表示し、ほかの会員がよく残している記事を分かるようにする。

## やること

- ブックマークを、会員と記事をつなぐ `bookmarks` テーブルで持つ。記事ごとのブックマークの数は、`articles.bookmarks_count`(counter cache)で持つ
- ログインした会員が、記事をブックマークする API と、外す API と、ブックマーク済みかを返す API を作る
- ログインした会員が、自分のブックマークした記事を、ブックマークした新しい順に、20件ずつのページに分けて取る API を作る
- 記事の一覧と詳細の API が返す記事に、ブックマークの数 `bookmarks_count` を足す
- 詳細画面に、ブックマークの数と、「ブックマークする」「ブックマークを外す」ボタンを置く。ボタンは、ログインしている間だけ表示する
- 一覧画面に、記事ごとのブックマークの数を表示する
- 自分のブックマークの一覧の画面(`/bookmarks`)を作る。ログインが必要で、「前へ」「次へ」でページを移る
- ログインしている間、ヘッダーに、ブックマークの一覧の画面へのリンクを置く

## やらないこと

- 一覧画面とブックマークの一覧の画面に、「ブックマークする」「ブックマークを外す」ボタンを置くこと。一覧の API が、ログインした会員ごとにブックマーク済みかを返す必要があり、ログインなしで呼べる一覧の API の作りが変わるため。会員は、詳細画面に移ってブックマークを付け外しする
- ブックマークの一覧の、タグとキーワードでの絞り込み
- ブックマークの数の順の並べ替え(よくブックマークされている記事の一覧など)
- ブックマークにメモやフォルダを付けること
- サンプルの記事(seed)へのブックマーク。サンプルの会員としてはログインできないため
- 一覧の速さの計測と、インデックスでの改善(Issue #61)

## 完了条件

<!-- Vitest では、記事とブックマークの API を呼ぶ関数と Firebase の SDK を偽物に差し替える。本物の Rails を通した流れは手動確認で確認する -->

モデル(`Bookmark`、`Article`)

- AC-1:会員が記事をブックマークしたとき(`Bookmark` を作ったとき)、記事の `bookmarks_count` は1増える。ブックマークを消したとき、記事の `bookmarks_count` は1減る
- AC-2:同じ会員と同じ記事の `Bookmark` がすでにある場合、DB は、2つ目の `Bookmark` を保存しない
- AC-3:記事を削除したとき、その記事のブックマークも削除される

API(`/api/articles/:id/bookmark`)

- AC-4:ログインした会員が `POST /api/articles/:id/bookmark` を送ったとき、API は、その会員のブックマークを作り、201 と、その記事の新しい `bookmarks_count` を返す
- AC-5:すでにブックマークした記事に `POST /api/articles/:id/bookmark` を送った場合、API は、ブックマークを増やさず、200 と、今の `bookmarks_count` を返す
- AC-6:ログインした会員が `DELETE /api/articles/:id/bookmark` を送ったとき、API は、その会員のブックマークだけを消し(ほかの会員のブックマークは残す)、200 と、その記事の新しい `bookmarks_count` を返す
- AC-7:ブックマークしていない記事に `DELETE /api/articles/:id/bookmark` を送った場合、API は、何も消さず、200 と、今の `bookmarks_count` を返す
- AC-8:ログインした会員が `GET /api/articles/:id/bookmark` を送ったとき、API は、その会員がブックマーク済みなら 204 を、ブックマークしていなければ 404 を返す
- AC-9:指定した ID の記事がない場合、`POST`、`DELETE`、`GET` の `/api/articles/:id/bookmark` は、404 と `{ "error": "not_found" }` を返す
- AC-10:ID トークンがない、または無効な場合、`POST`、`DELETE`、`GET` の `/api/articles/:id/bookmark` は、401 を返し、ブックマークを変えない

API(`GET /api/bookmarks`)

- AC-11:ログインした会員が `GET /api/bookmarks` を送ったとき、API は、その会員がブックマークした記事だけを、ブックマークした新しい順に並べ、`page` で指定したページの 20件を返す。記事の項目と、ページの情報 `meta` の形は、`GET /api/articles` と同じ
- AC-12:`page` を指定しない場合と、`page` が1以上の整数でない場合、`GET /api/bookmarks` は1ページ目を返す。`page` が最後のページより後の場合、200 と空の `articles` と `meta` を返す
- AC-13:ブックマークが1件もない場合、`GET /api/bookmarks` は、200 と空の `articles` と、`total_count` と `total_pages` が 0 の `meta` を返す
- AC-14:ID トークンがない、または無効な場合、`GET /api/bookmarks` は 401 を返す

API(`/api/articles`)

- AC-15:`GET /api/articles` と `GET /api/articles/:id` が返す記事は、ブックマークの数 `bookmarks_count` を含む
- AC-16:`GET /api/articles` の並び順、ページ分け、タグとキーワードでの絞り込みは、Issue #58 のまま変わらない(Issue #58 までの request spec のまま確認する)

ブックマークの API を呼ぶ関数

- AC-17:ブックマーク済みかを取る関数は、`GET /api/articles/:id/bookmark` を送り、204 なら `true` を、404 なら `false` を返す。ほかの失敗では、エラーを投げる
- AC-18:ブックマークする関数と外す関数は、`POST` と `DELETE` の `/api/articles/:id/bookmark` を送り、API が返した `bookmarks_count` を返す。失敗では、エラーを投げる
- AC-19:ブックマークの一覧を取る関数は、指定したページを `GET /api/bookmarks?page=N` で取り、記事とページの情報を返す。失敗では、エラーを投げる

詳細画面(`/articles/:id`)

- AC-20:詳細画面は、記事のブックマークの数を、「ブックマーク 3」のように表示する
- AC-21:ログインしていて、ブックマークしていない記事のとき、詳細画面は「ブックマークする」ボタンを表示する。押したとき、詳細画面は、記事をブックマークし、ボタンを「ブックマークを外す」に変え、数を API が返した数にする
- AC-22:ログインしていて、ブックマーク済みの記事のとき、詳細画面は「ブックマークを外す」ボタンを表示する。押したとき、詳細画面は、ブックマークを外し、ボタンを「ブックマークする」に変え、数を API が返した数にする
- AC-23:未ログインの間、詳細画面は、ブックマークのボタンを表示しない(数は表示する)
- AC-24:詳細画面を開いたまま、会員がログインしたとき、詳細画面は、ブックマーク済みかを取り、ボタンを表示する。ログアウトしたとき、ボタンを消す
- AC-25:ブックマーク済みかを取れなかった場合、詳細画面は、ボタンを表示しない(エラーの文は出さない)
- AC-26:ブックマークの付け外しに失敗した場合、詳細画面は「ブックマークを変更できませんでした」と表示し、ボタンと数を変えない

一覧画面(`/`)

- AC-27:一覧画面は、記事ごとに、ブックマークの数を「ブックマーク 3」のように表示する

ブックマークの一覧の画面(`/bookmarks`)

- AC-28:ブックマークの一覧の画面は、記事のタイトル(詳細画面へのリンク)、抜粋、投稿日時、タグ(一覧画面の絞り込みへのリンク)、ブックマークの数を、API が返した順に表示する。また、一覧を取れたかどうかにかかわらず、画面の一番下に、一覧画面(`/`)への「一覧に戻る」リンクを表示する
- AC-29:ブックマークの一覧の画面は、「2 / 3 ページ」のように、今のページと全ページ数を表示する。2ページ目以降では「前へ」(`/bookmarks?page=N-1`)を、最後のページより前では「次へ」(`/bookmarks?page=N+1`)を表示する
- AC-30:ブックマークの一覧の画面を開いたまま、表示するページが変わったとき、ブックマークの一覧の画面は、そのページの記事を取り直して表示する
- AC-31:ブックマークが1件もない場合、ブックマークの一覧の画面は「ブックマークした記事はまだありません」と表示し、ページの表示と「前へ」「次へ」を表示しない
- AC-32:ブックマークはあるが、開いたページに記事がない場合(最後のページより後)、ブックマークの一覧の画面は「このページには記事がありません」と、1ページ目(`/bookmarks`)へのリンクを表示する
- AC-33:ブックマークの一覧を取れなかった場合、ブックマークの一覧の画面は「ブックマークを取得できませんでした」と表示する

ルーター

- AC-34:`/bookmarks?page=2` を開いたとき、ルーターは、ブックマークの一覧の画面にページ番号 2 を渡す。`page` がない場合、または数でない場合は、ページ番号 1 を渡す
- AC-35:未ログインで `/bookmarks` を開いたとき、ルーターは、一覧画面(`/`)に移す

ヘッダー

- AC-36:ログインしている間、ヘッダーは、ブックマークの一覧の画面(`/bookmarks`)への「ブックマーク」リンクを表示する。未ログインの間は表示しない

全体

- AC-37:ローカルで、ログインして記事の詳細画面を開き、「ブックマークする」を押したとき、数が1増え、ボタンが「ブックマークを外す」になる。再読み込みしても、ボタンと数は保たれる。一覧画面の、その記事の数も1増えている。ヘッダーの「ブックマーク」を押すと、その記事がブックマークの一覧に表示される。詳細画面で「ブックマークを外す」を押すと、ブックマークの一覧から消える(手動確認)
- AC-38:ローカルで、マイグレーションを `bin/rails db:rollback` で2つ戻し、`bin/rails db:migrate` で戻せる(手動確認)
- AC-39:PR の CI の4つのジョブが成功する

本番(マージ後)

- AC-40:マージ後の自動デプロイで、マイグレーションが本番に入る。本番で、オーナーがログインして記事をブックマークしたとき、詳細画面の数が1増え、ブックマークの一覧の画面に、その記事が表示される(手動確認。結果は PR のコメントに残す)

## 設計

### 変更するファイル

機能のタスクなので、部品ごとに、テストを先に書いてから実装する(テストのコミットの時点では、テストは失敗する)。

1. `docs/specs/059-bookmark-articles.md`:この仕様書
2. `docs/notes/erd.md`:`bookmarks` のカラムと、`articles.bookmarks_count` を描く(状態は「予定」。仕様書を承認する前に、構成を図で見るために描いた)
3. `api/db/migrate/…_create_bookmarks.rb`:`bookmarks` テーブル(`db/schema.rb` の更新も含む)
4. `api/db/migrate/…_add_bookmarks_count_to_articles.rb`:`articles.bookmarks_count`(`db/schema.rb` の更新も含む)
5. `docs/notes/erd.md`:`bookmarks` の状態を「作った」にする
6. `api/spec/models/bookmark_spec.rb`:`Bookmark` のテスト(AC-1、AC-2)
7. `api/app/models/bookmark.rb`:会員と記事への関連と、counter cache
8. `api/spec/models/article_spec.rb`:記事を削除したときのブックマークのテスト(AC-3)
9. `api/app/models/article.rb`:ブックマークとの関連
10. `api/app/models/member.rb`:ブックマークと、ブックマークした記事との関連
11. `api/app/controllers/concerns/article_list_renderable.rb` と `api/app/controllers/api/articles_controller.rb`:記事の一覧のページ分けと、一覧の記事の JSON を、concern に移す(1つの移動なので、2つのファイルを1つのコミットにする。振る舞いは変えず、AC-16 を Issue #58 までの request spec で確認する)
12. `api/spec/requests/api/articles_spec.rb`:`bookmarks_count` の request spec(AC-15)
13. `api/app/controllers/concerns/article_list_renderable.rb` と `api/app/controllers/api/articles_controller.rb`:一覧と詳細の記事に `bookmarks_count` を足す
14. `api/spec/requests/api/bookmarks_spec.rb`:ブックマークの request spec(AC-4〜AC-14)
15. `api/config/routes.rb`:ブックマークの API のルート
16. `api/app/controllers/api/bookmarks_controller.rb`:ブックマークの作成、削除、確認、一覧
17. `web/src/api/articles.ts`:記事の型に `bookmarks_count` を足す(型だけの変更なので、vue-tsc で確認する)
18. `web/src/api/__tests__/bookmarks.spec.ts`:ブックマークの API を呼ぶ関数のテスト(AC-17〜AC-19)
19. `web/src/api/bookmarks.ts`:ブックマークの API を呼ぶ関数
20. `web/src/views/__tests__/ArticleDetailView.spec.ts`:詳細画面のテスト(AC-20〜AC-26)
21. `web/src/views/ArticleDetailView.vue`:ブックマークの数とボタン
22. `web/src/views/__tests__/ArticleListView.spec.ts`:一覧画面のテスト(AC-27)
23. `web/src/views/ArticleListView.vue`:ブックマークの数
24. `web/src/views/__tests__/BookmarkListView.spec.ts`:ブックマークの一覧の画面のテスト(AC-28〜AC-33)
25. `web/src/views/BookmarkListView.vue`:ブックマークの一覧の画面
26. `web/src/router/__tests__/index.spec.ts`:ブックマークの一覧の画面のルートのテスト(AC-34、AC-35)
27. `web/src/router/index.ts`:`/bookmarks` のルート
28. `web/src/__tests__/App.spec.ts`:ヘッダーのリンクのテスト(AC-36)
29. `web/src/App.vue`:ヘッダーの「ブックマーク」リンク
30. `docs/architecture.md`:機能一覧、画面、API、データモデルの表にブックマークを足す

### 入出力

`POST /api/articles/:id/bookmark`(新規)

- リクエスト:body なし。ログインが必要
- 成功:新しく作ったときは 201、すでにあったときは 200。どちらも、その記事のブックマークの数を返す

  ```json
  { "bookmarks_count": 4 }
  ```

- 404:記事がない。`{ "error": "not_found" }`
- 401:ID トークンがない、または無効。`{ "error": "unauthorized" }`

`DELETE /api/articles/:id/bookmark`(新規)

- リクエスト:body なし。ログインが必要
- 成功:200。ブックマークがなかったときも 200。どちらも、`POST` と同じ形で、その記事のブックマークの数を返す
- 404、401:`POST` と同じ

`GET /api/articles/:id/bookmark`(新規)

- リクエスト:ログインが必要
- ブックマーク済み:204(body なし)
- ブックマークしていない、または記事がない:404。`{ "error": "not_found" }`
- 401:`POST` と同じ

`GET /api/bookmarks`(新規)

- リクエスト:クエリ文字列の `page`(省略できる)。ログインが必要
- 成功:200。形は `GET /api/articles` と同じ。記事は、ブックマークした新しい順に並ぶ

  ```json
  {
    "articles": [
      {
        "id": 21,
        "title": "Rails の N+1 クエリを Bullet で見つける",
        "excerpt": "一覧画面で、関連するデータを…",
        "tag_names": ["backend", "rails"],
        "bookmarks_count": 4,
        "member_id": 1,
        "created_at": "2026-12-13T07:33:06.000Z",
        "updated_at": "2026-12-13T07:33:06.000Z"
      }
    ],
    "meta": { "page": 1, "per_page": 20, "total_count": 1, "total_pages": 1 }
  }
  ```

- 401:`POST /api/articles/:id/bookmark` と同じ

`GET /api/articles`、`GET /api/articles/:id`、`POST /api/articles`、`PATCH /api/articles/:id`

- 返す記事に `bookmarks_count` が加わる。ほかは Issue #58 のまま

画面

| パス | ログイン | 表示 |
|---|---|---|
| `/`(変更) | 不要 | 記事ごとの「ブックマーク N」。ほかは Issue #58 のまま |
| `/articles/:id`(変更) | 不要 | 「ブックマーク N」。ログイン中は「ブックマークする」か「ブックマークを外す」のボタン。ほかは Issue #57 のまま |
| `/bookmarks`、`/bookmarks?page=N`(新規) | 必要 | 自分がブックマークした記事の一覧(タイトル、抜粋、投稿日時、タグ、「ブックマーク N」)。「前へ」「次へ」。一覧画面への「一覧に戻る」リンク。ブックマークがなければ「ブックマークした記事はまだありません」 |
| ヘッダー(変更) | — | ログイン中は「ブックマーク」リンク(`/bookmarks`) |

ブックマークの API を呼ぶ関数(`src/api/bookmarks.ts`)

| 関数 | 受け取るもの | 返すもの |
|---|---|---|
| `fetchBookmarked(articleId)` | 記事の ID | ブックマーク済みなら `true`、していなければ `false`。ほかの失敗はエラーを投げる |
| `createBookmark(articleId)` | 記事の ID | その記事の新しいブックマークの数。失敗はエラーを投げる |
| `deleteBookmark(articleId)` | 記事の ID | その記事の新しいブックマークの数。失敗はエラーを投げる |
| `fetchBookmarks({ page })` | ページ番号 | `{ articles: ArticleSummary[], meta: PageMeta }`。失敗はエラーを投げる |

### データモデル

`bookmarks`(新規)

| カラム | 型 | 制約 |
|---|---|---|
| `id` | bigint | 主キー |
| `member_id` | bigint | 必須、`members` への外部キー |
| `article_id` | bigint | 必須、`articles` への外部キー、インデックス |
| `created_at`、`updated_at` | datetime | 必須 |

- (`member_id`, `article_id`)に一意のインデックスを付ける

`articles`(変更)

| カラム | 型 | 制約 |
|---|---|---|
| `bookmarks_count` | integer | 必須、既定値 0 |

- 関連:会員(`members`)と記事(`articles`)は、ブックマークについて多対多で、`bookmarks` が間をつなぐ。`Member` は `has_many :bookmarked_articles, through: :bookmarks, source: :article` を持つ

### 判断したこと

- **ブックマークは、`bookmarks` テーブルの行で持つ**。[docs/notes/erd.md](../notes/erd.md) の予定どおり。記事の行は全会員で共有するので、`articles` に「ブックマーク済み」のカラムを置いても、会員ごとの違いを表せないため
- **同じ会員が同じ記事を二重にブックマークしないことは、一意のインデックスで DB が守る**。Issue #57 の `article_tags` と同じ考え方。2つのリクエストがほぼ同時に届いても、DB が2つ目の行を拒む。`member_id` だけのインデックスは作らない。(`member_id`, `article_id`)のインデックスが、`member_id` で探すときにも使えるため。`article_id` のインデックスは、記事を削除するときに、その記事のブックマークを探すのに使う
- **記事ごとのブックマークの数は、`articles.bookmarks_count` に持つ(counter cache)**。`Bookmark` の `belongs_to :article, counter_cache: true` で、Rails が、ブックマークの行を作るたびに1増やし、消すたびに1減らす。一覧画面で記事ごとに `bookmarks` の行を数えると、記事の件数(最大 20)だけ SQL が増える(N+1 クエリ)。数をカラムに持てば、記事を読むだけで数が分かる。Rails は、数を `UPDATE articles SET bookmarks_count = bookmarks_count + 1` のように DB の中で足すので、2人の会員が同時にブックマークしても、数がずれない
- **既にある記事の `bookmarks_count` は、既定値の 0 で始める**。このタスクより前に、ブックマークは1件もないため。数を数え直す処理(`reset_counters`)は要らない
- **ブックマーク済みかは、専用の API(`GET /api/articles/:id/bookmark`)で返す**。詳細の API(`GET /api/articles/:id`)は、ログインなしで呼べ、誰にでも同じ記事を返す。詳細の API に会員ごとの `bookmarked` を足すと、「ID トークンがなくても通し、あれば会員を特定する」仕組みを `FirebaseAuthenticatable` に足す必要がある。また、詳細画面は、Firebase の SDK がログイン状態を読み込み終わるまで、記事を取るのを待つ必要がある。専用の API なら、今の `authenticate_member!` をそのまま使え、詳細画面は、`fetchMe` と同じく、ログイン状態を見張って取れる
- **ブックマーク済みかの API は、済みなら 204、未なら 404 を返す**。`/api/articles/:id/bookmark` は、その会員のブックマークという1つのもの(Rails の単数形のリソース `resource :bookmark`)を指す。ブックマークがあれば「ある」(body は要らないので 204)、なければ「ない」(404)と返す。記事がないときも 404 になるが、詳細画面は、先に記事の詳細の API で記事がないことを知るので、区別しなくてよい
- **ブックマークする API と外す API は、同じリクエストを2回送っても、エラーにしない**。ボタンを続けて押したときや、別のタブで先に付け外ししたときに、会員にエラーを見せないため。ブックマークする API は、新しく作ったときは 201、すでにあったときは 200 を返す。外す API は、ブックマークがなくても 200 を返す
- **ブックマークする API と外す API は、その記事の新しい `bookmarks_count` を返す**。詳細画面が、記事を取り直さずに、数を更新できるようにするため。詳細画面で数を1足したり引いたりする方法もあるが、ほかの会員が同時に付け外しした分がずれる
- **自分の記事も、ブックマークできる**。自分の記事を読み返す使い方もあり、禁止する理由がないため
- **ブックマークの一覧は、ブックマークした新しい順に並べる**。会員が最近残した記事ほど、読み返したい可能性が高いため。記事の作成日時の順ではない。ブックマークした日時が同じなら、ブックマークの ID の大きい順にする(Issue #56 の記事の一覧と同じ考え方)
- **ブックマークの一覧の API は、`GET /api/bookmarks` にし、記事の一覧の API と同じ形で返す**。画面は、記事の一覧と同じ型(`ArticleSummary`、`PageMeta`)で扱える。`GET /api/articles?bookmarked=true` のように記事の一覧の API に足す方法もあるが、ログインなしで呼べる API に、ログインが必要な条件が混ざるため
- **記事の一覧のページ分けと、一覧の記事の JSON は、concern(`ArticleListRenderable`)に移し、記事の一覧の API とブックマークの一覧の API で使う**。どちらの API も、20件ずつのページ分け、`page` の扱い、抜粋の作り方、`meta` の形が同じ。`BookmarksController` に同じコードを書くと、2か所を同じに保つ手間が残る。移す前後で記事の一覧の API の振る舞いが変わらないことは、Issue #58 までの request spec で確かめる
- **ブックマークの API は、`Api::BookmarksController` の1つにまとめる**。ルートは、記事ごとのブックマーク(`resources :articles` の中の `resource :bookmark`、`show`、`create`、`destroy`)と、ブックマークの一覧(`resources :bookmarks`、`index`)の2つ。どちらも「ログインした会員のブックマーク」を扱うため
- **記事を削除したときは、その記事のブックマークも、`dependent: :destroy` で消す**。外部キーがあるので、記事だけを消そうとすると、DB がエラーにする
- **ボタンは、詳細画面だけに置く**。理由は「やらないこと」に書いた
- **ブックマークの付け外しに失敗したときの文は、「ブックマークを変更できませんでした」の1つにする**。付けるときと外すときで文を分けると、画面の分岐とテストが増えるため。どちらを押したかは、会員が分かっている
- **ブックマーク済みかを取れなかったときは、ボタンを出さないだけにする**。詳細画面の `fetchMe` と同じ。記事を読むことには影響しないため
- **ブックマークの一覧の画面は、一覧画面とは別の画面(`BookmarkListView`)にし、記事の表示は、それぞれの画面に書く**。ブックマークの一覧の画面には、検索の欄とタグの絞り込みがなく、一覧画面と共通にすると、分岐が増えるため。記事1件の表示(タイトル、抜粋、投稿日時、タグ、数)を共通の部品にする方法もあるが、Issue #57 のタグの表示と同じく、表示を並べるだけの数行なので、部品に分けない
- **ブックマークの一覧の画面のページ番号は、記事の一覧と同じく、URL のクエリ文字列 `/bookmarks?page=N` に持たせ、ルーターが props で渡す**。再読み込みやブラウザの「戻る」でも、ページが保たれる
- **ブックマークの一覧の画面は、ログインが必要な画面にする(`requiresAuth`)**。未ログインでは、見せるブックマークがないため。投稿画面と同じく、ルーターのガードが一覧画面に移す
- **ブックマークの一覧の画面の一番下に、一覧画面(`/`)への「一覧に戻る」リンクを置く**。詳細画面と同じ。ブラウザの履歴で直前の画面に戻す方法(`router.back()`)もあるが、ヘッダーの「ブックマーク」リンクはどの画面からでも押せるので、直前の画面は決まらない。また、URL を直接開いたときは、戻る先がない
- **ヘッダーの「ブックマーク」リンクは、ログインしている間だけ表示する**。ログアウトのボタンと同じく、ログインの状態の確認が終わってから表示する
