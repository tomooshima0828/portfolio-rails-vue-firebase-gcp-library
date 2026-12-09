# 記事の詳細を API と画面で表示する

Issue: #62

## 目的

1件の記事を返す API と、記事の詳細画面を作る。フェーズ3の編集・削除(#55)、タグ(#57)、ブックマーク(#59)は、どれも「1件の記事」の API と画面を土台にするため、最初に作る。

## やること

- 1件の記事を返す API `GET /api/articles/:id` を作る。ログインは不要。返す項目は、一覧の API と同じにする
- 記事の詳細画面 `/articles/:id` を作る。タイトル、本文、投稿日時と、一覧画面へのリンクを表示する
- 一覧画面の記事のタイトルを、詳細画面へのリンクにする
- ローカルの開発環境(Vite の開発サーバー)で動いているときだけ、ヘッダーに「Development」と表示する。本番と見分けるため。記事の詳細とは関係ないが、小さい変更なので、オーナーの判断で、このブランチで一緒に入れる

## やらないこと

- 記事の編集・削除(#55)
- ページネーションと、一覧画面に本文を表示するかどうかの見直し(#56)
- 書いた会員の名前の表示。会員に名前の項目がまだないため
- 404 の返し方を、ほかのコントローラーと共通にすること。使うコントローラーが1つのうちは、`ArticlesController` の中に置く

## 完了条件

<!-- Vitest では、記事の API を呼ぶ関数と Firebase の SDK を偽物に差し替える。本物の Rails を通した流れは手動確認で確かめる -->

API

- AC-1:指定した ID の記事があるとき、`GET /api/articles/:id` は、200 とその記事を返す。返す項目は、`GET /api/articles` の記事と同じにする
- AC-2:ログインしていなくても、`GET /api/articles/:id` は 200 を返す
- AC-3:指定した ID の記事がない場合、`GET /api/articles/:id` は、404 と `{ "error": "not_found" }` を返す

記事の API を呼ぶ関数

- AC-4:記事を1件取る関数は、`GET /api/articles/:id` が返した記事を返す
- AC-5:`GET /api/articles/:id` が 404 を返した場合、記事を1件取る関数は、`null` を返す
- AC-6:`GET /api/articles/:id` が 404 以外の失敗(500 など)を返した場合、記事を1件取る関数は、エラーを投げる

詳細画面(`/articles/:id`)

- AC-7:詳細画面は、記事のタイトル、本文、投稿日時と、一覧画面(`/`)へのリンクを表示する
- AC-8:記事がない場合、詳細画面は「記事が見つかりません」と表示する
- AC-9:記事を取れなかった場合(404 以外)、詳細画面は「記事を取得できませんでした」と表示する

一覧画面(`/`)

- AC-10:一覧画面の記事のタイトルは、その記事の詳細画面(`/articles/:id`)へのリンクになっている

ガード

- AC-11:未ログインの会員が `/articles/:id` を開いたとき、ガードは詳細画面を開く
- AC-12:ログインしている会員が `/articles/new` を開いたとき、ガードは、詳細画面ではなく投稿画面を開く(#12 のテストのまま確かめる)

全体

- AC-13:ローカルで、一覧画面の記事のタイトルを押したとき、その記事の詳細画面が開き、本文の改行が改行のまま表示される(手動確認)
- AC-14:ローカルで、ブラウザのアドレス欄に、ない記事の `localhost:5173/articles/99999` を入れて開いたとき、「記事が見つかりません」と表示される(手動確認)
- AC-15:PR の CI の4つのジョブが成功する

ヘッダー(`App.vue`)

- AC-16:Vite の開発サーバーで動いているとき、ヘッダーは「Development」と表示する
- AC-17:ビルドしたもの(本番)で動いているとき、ヘッダーは「Development」を表示しない

## 設計

### 変更するファイル

機能のタスクなので、テストを先に書く(2〜6 の時点ではテストは失敗する)。

1. `docs/specs/062-article-detail.md`:この仕様書
2. `api/spec/requests/api/articles_spec.rb`:`GET /api/articles/:id` の request spec(AC-1〜AC-3)
3. `web/src/api/__tests__/articles.spec.ts`:記事を1件取る関数のテスト(AC-4〜AC-6)
4. `web/src/views/__tests__/ArticleDetailView.spec.ts`:詳細画面のテスト(AC-7〜AC-9)
5. `web/src/views/__tests__/ArticleListView.spec.ts`:一覧画面のタイトルのリンクのテスト(AC-10)
6. `web/src/router/__tests__/index.spec.ts`:詳細画面のガードのテスト(AC-11)
7. `api/config/routes.rb`:`resources :articles` の `only` に `show` を足す
8. `api/app/controllers/api/articles_controller.rb`:`show` と、記事がないときに 404 を返す `rescue_from`
9. `web/src/api/articles.ts`:記事を1件取る関数 `fetchArticle`
10. `web/src/views/ArticleDetailView.vue`:詳細画面
11. `web/src/views/ArticleListView.vue`:記事のタイトルを、詳細画面へのリンクにする
12. `web/src/router/index.ts`:詳細画面の登録
13. `web/src/__tests__/App.spec.ts`:「Development」の表示のテスト(AC-16、AC-17)
14. `web/src/App.vue`:ヘッダーに「Development」の表示を足す
15. `docs/architecture.md`:「画面」と「API」の表に詳細を足し、「機能一覧」の状態を直す。画面の説明に、「Development」の表示を足す

### 入出力

`GET /api/articles/:id`

- リクエスト:なし(ログインは不要)
- 成功:200。記事の項目は、`GET /api/articles` の記事と同じ

  ```json
  {
    "id": 1,
    "title": "Rails の N+1 を見つける",
    "body": "Bullet を入れて…",
    "member_id": 1,
    "created_at": "2026-11-03T01:00:00.000Z",
    "updated_at": "2026-11-03T01:00:00.000Z"
  }
  ```

- 失敗:404(指定した ID の記事がない。ID が数字で始まらない場合も含む。`1abc` のように数字で始まる場合は、Rails が先頭の数字だけを読むので、`1` の記事を返す)

  ```json
  { "error": "not_found" }
  ```

画面

| パス | ログイン | 表示 |
|---|---|---|
| `/articles/:id` | 不要 | タイトル、本文(改行はそのまま)、投稿日時、一覧画面へのリンク。記事がなければ「記事が見つかりません」。取れなければ「記事を取得できませんでした」 |
| `/`(変更) | 不要 | 記事のタイトルを、詳細画面へのリンクにする。ほかは #12 のまま |
| ヘッダー(全画面で共通。変更) | — | Vite の開発サーバーで動いているときだけ、「Development」と表示する(背景は黄色)。ほかは #12 のまま |

記事の API を呼ぶ関数(`src/api/articles.ts`)

| 関数 | 受け取るもの | 返すもの |
|---|---|---|
| `fetchArticle(id)` | 記事の ID(画面のパスから取った文字列) | 記事。404 なら `null`。それ以外の失敗はエラーを投げる |

### 判断したこと

- **詳細の API は、ログインなしで呼べる**。一覧の API と同じく、「ノウハウ図書館」の記事は誰でも読めるのが自然なため(#10 の判断と同じ)
- **記事がないときは、404 と `{ "error": "not_found" }` を返す**。401 の `{ "error": "unauthorized" }` と形をそろえるため。`Article.find` が投げる `ActiveRecord::RecordNotFound` を、`rescue_from` で受けて返す。何もしないと Rails の決まった形で 404 が返り、本番と開発で本文の形が変わるため、自分で書く
- **`rescue_from` は、`ArticlesController` に置く**。今これを使うのは記事の API だけなので、共通の場所(`ApplicationController`)には置かない。ブックマーク(#59)などで2つ目のコントローラーが必要になったときに移す
- **`fetchArticle` は、404 だけを `null` で返し、ほかの失敗はエラーを投げる**。消された記事の URL を開くことはありうるので、画面は「見つからない」と「取れなかった」を分けて伝える。#12 の `createArticle` が 422 だけを戻り値で返すのと同じ考え方にする
- **`fetchArticle` は、ID を `encodeURIComponent` してパスに入れる**。ID は画面のパス(会員がアドレス欄に入れられる値)から取るので、`/` や `?` が入っても、別の API のパスにならないようにするため
- **本文の改行は、CSS の `white-space: pre-wrap` でそのまま表示する**。本文を HTML として埋め込む方法(`v-html`)は、書いた会員が仕込んだスクリプトが、読んだ会員のブラウザで動く危険(XSS)があるため使わない。CSS の表示は Vitest の環境では確かめられないので、手動確認(AC-13)で確かめる
- **一覧画面の本文の表示は、この Issue では変えない**。一覧を軽くするかは、一覧の API を変えるページネーション(#56)で一緒に決めるほうが、変更が1回で済むため
- **詳細画面は、画面が出たときに1回だけ記事を取る**。詳細画面から別の記事の詳細画面へ移るリンクはまだないので、パスの ID の変化を見張る処理は書かない。必要になった Issue で足す
- **`/articles/new` と `/articles/:id` は、Vue Router が区別する**。Vue Router は、`:id` のような変わる部分のあるパスより、決まった文字だけのパスを優先する。`new` という ID の記事として開かれることはないので、登録の順番には頼らない。これを AC-12 で確かめる
- **本番で `/articles/1` を直接開いても、詳細画面が出る**。`firebase.json` が `/api/**` 以外のすべてのパスに `index.html` を返すため、設定の変更は必要ない
- **「Development」の表示は、Vite の `import.meta.env.DEV` で決める**。Vite が、開発サーバーでは `true`、`npm run build` で作ったものでは `false` にする値。ビルドのしかたで自動で決まるので、本番に誤って表示されることがない。`.env` に独自の値(`VITE_APP_ENV` など)を足す方法は、設定の手間が増え、本番での設定し忘れで表示される危険もあるので選ばない。テストでは、Vitest の `vi.stubEnv` で `DEV` を切り替えて確かめる
