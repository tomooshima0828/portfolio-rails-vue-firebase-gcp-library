# Knowledge Library

会員がノウハウ記事を投稿・検索・ブックマークできる Web サービス。
Rails エンジニアとしての設計・開発・運用のスキルを、本番で動くアプリと、その記録で示すポートフォリオ。

| 分類 | 使っている技術 |
|---|---|
| バックエンド | ・Ruby 3.4<br>・Rails 8.1(API モード)<br>・PostgreSQL 17(データベース) |
| フロントエンド | ・Vue 3<br>・TypeScript<br>・Vite(開発用サーバーとビルド)<br>・Vue Router(画面の切り替え)<br>・Pinia(ログイン状態の管理) |
| テスト・静的解析 | ・RSpec(Rails のテスト)<br>・Vitest(Vue のテスト)<br>・RuboCop(コーディング規約の静的解析)<br>・Brakeman(Rails のコードの脆弱性診断)<br>・bundler-audit(依存ライブラリの脆弱性診断)<br>・vue-tsc(TypeScript の型チェック) |
| Firebase | ・Authentication(ログイン)<br>・Hosting(画面の配信) |
| Google Cloud | ・Cloud Run(Rails を動かすサーバー)<br>・Cloud SQL(本番のデータベース)<br>・Artifact Registry(Docker イメージの保管)<br>・Secret Manager(パスワードなどの保管)<br>・IAM(権限の管理)<br>・Workload Identity 連携(鍵ファイルを使わない認証)<br>・Cloud Logging(ログの記録)<br>・Error Reporting(エラーの一覧) |
| 開発環境・CI/CD | ・Docker Compose(開発環境の起動)<br>・GitHub Actions(テストとデプロイの自動実行) |

各技術の用途などの詳細と今後の導入予定については [技術一覧](#技術一覧) を参照のこと。

## アプリの概要

- 本番環境:https://knowledge-library-prod.web.app
- ローカル開発環境:<http://localhost:5173>([起動の手順](#ローカル開発))
- GitHub リポジトリ:<https://github.com/tomooshima0828/portfolio-rails-vue-firebase-gcp-library>
- GitHub Projects(Issue の状態と見積もり):<https://github.com/users/tomooshima0828/projects/3/views/2>
- 主な機能:
  - Google ログイン
  - 記事の投稿・編集・削除
  - キーワード検索、タグの絞り込み、並び順の切り替え(新しい順・古い順)
  - ブックマーク
- テーブル設計:[ERD(テーブルと関連の図)](docs/notes/erd.md)

## 開発フェーズ

各フェーズの目標と範囲は [docs/roadmap.md](docs/roadmap.md) にある。

| フェーズ | 内容 | 状態 |
|---|---|---|
| 1 | ログインから記事の投稿・一覧まで(ローカル)、CI | 完了(2026-11-09) |
| 2 | 本番へのデプロイ | 完了(2026-12-04) |
| 3 | 記事機能(編集・削除、タグ、検索、ブックマーク) | 完了(2026-12-23) |
| 4 | 運用・負荷対策(監視、負荷試験、障害対応手順書) | 次に着手 |
| 5 | 残りの機能(サムネイル画像、Firestore を使うリアルタイム機能) | 未着手 |

## このリポジトリで確認できるスキル

リンクから、設計の理由、手順、計測の結果を確認できる。今後の実装の順番は [docs/roadmap.md](docs/roadmap.md) を参照のこと。

### 開発と運用

| スキル | 実装済み | 今後実装予定 |
|---|---|---|
| Firebase / Google Cloud での開発と運用 | ・Firebase Auth のログインを Rails 側で検証<br>・Rails を Cloud Run + Cloud SQL で本番運用<br>・Vue を Firebase Hosting で配信 | ・Firestore でリアルタイム機能 |
| Git / GitHub を使った開発 | ・GitHub Flow<br>・Issue 起点の PR<br>・PR テンプレート<br>・ブランチ保護 | — |
| チーム開発の進め方 | ・Issue<br>・見積もり<br>・PR<br>・CI の成功を必須にしたマージ<br>・[開発の進め方](docs/development-flow.md) | — |
| セキュリティ | ・ID トークン検証の自前実装とそのテスト<br>・Secret Manager<br>・最小権限の IAM<br>・鍵ファイルを使わない CI デプロイ([ADR 0009](docs/adr/0009-deploy-with-workload-identity-federation.md)) | ・Firestore セキュリティルールとそのテスト |
| Web サービスのインフラ | ・Docker → Artifact Registry → Cloud Run<br>・Cloud SQL<br>・Firebase Hosting<br>・[構成](docs/architecture.md)と、選んだ理由([ADR](docs/adr/)) | ・Cloud Storage |
| 負荷・障害対策 | ・インデックス設計([ADR 0012](docs/adr/0012-article-indexes.md))<br>・[Cloud Run のスケール設定と DB 接続数の計算](docs/production-setup.md#6-スケールの設定35)<br>・構造化ログと Error Reporting([ADR 0010](docs/adr/0010-structured-logging-without-gems.md))<br>・[稼働時間チェックとメール通知](docs/production-setup.md#9-稼働時間チェックとアラート79) | ・レイテンシとエラー率のアラート<br>・負荷試験(k6)<br>・障害対応手順書<br>・N+1 の検出(Bullet) |
| Ruby on Rails での開発 | ・実務経験<br>・本リポジトリのコード品質(テスト、静的解析、設計の説明) | — |
| AI を使った開発 | ・Claude Code を使った[開発フロー](docs/development-flow.md)を docs に記録 | — |
| AI を使うときの機密情報の扱い | ・[AI に渡さない情報の線引き](docs/ai-guideline.md)<br>・それを仕組みで守る[設定](.claude/settings.json) | — |

### 改善とリード

| スキル | 実装済み | 今後実装予定 |
|---|---|---|
| 性能の計測と改善 | ・計測 → 改善 → 再計測の[記録](docs/measurements/061-articles-index.md)<br>・検索の SQL を 524ms から 8ms に短縮(ローカルの DB、記事 10万件、3文字以上の語) | — |
| 設計判断と、その共有 | ・設計判断の記録([ADR](docs/adr/)) | ・レビュー観点の明文化 |
| AI を使った開発の仕組み作り | ・プロジェクト用の [CLAUDE.md](CLAUDE.md) | ・カスタムコマンド / スキル<br>・プロンプトの整備 |

## 技術一覧

優先度の意味:

- **A**:このアプリの中心となる技術
- **B**:中心となる技術を補い、運用の安定、性能、開発の効率を高める技術
- **C**:必要になったときに検討する技術

### 導入済み

#### バックエンド(Rails)

| 技術 | 用途 | 優先度 |
|---|---|---|
| Ruby 3.4 / Rails 8(API モード) | 記事・タグ・ブックマークの API | A |
| PostgreSQL | 本番は Cloud SQL、ローカルは Docker | A |
| jwt gem(Firebase ID トークンの検証を自前実装) | Firebase Auth のログインを Rails 側で受ける | A |
| RSpec | request spec 中心のテスト | A |
| RuboCop / Brakeman / bundler-audit | 静的解析、脆弱性チェック | A |
| ILIKE + pg_trgm(PostgreSQL の拡張) | 記事のキーワード検索([ADR 0011](docs/adr/0011-search-articles-with-ilike.md)、[ADR 0012](docs/adr/0012-article-indexes.md)) | B |

rack-cors は使わない。画面と API が同じオリジンになるため([ADR 0008](docs/adr/0008-proxy-api-through-firebase-hosting.md))。

#### フロントエンド(Vue)

| 技術 | 用途 | 優先度 |
|---|---|---|
| Vue 3 / TypeScript / Vite | SPA 本体 | A |
| Vue Router / Pinia | 画面遷移、ログイン状態の管理 | A |
| Firebase JS SDK | ログイン、ID トークンの取得 | A |
| Vitest / vue-tsc | 単体テスト、型チェック | A |

#### Firebase

| 技術 | 用途 | 優先度 |
|---|---|---|
| Firebase Authentication | Google ログイン。発行された ID トークンを Rails が検証する | A |
| Firebase Hosting | Vue の配信。`/api` は Cloud Run へ転送 | B |

#### Google Cloud

| 技術 | 用途 | 優先度 |
|---|---|---|
| Cloud Run | Rails の実行基盤 | A |
| Artifact Registry | Docker イメージの置き場 | A |
| Cloud SQL for PostgreSQL | 本番 DB | A |
| Secret Manager | `RAILS_MASTER_KEY`、DB パスワードなど | A |
| IAM(サービスアカウント、最小権限) | Cloud Run・CI それぞれに必要な権限だけを付与 | A |
| Cloud Logging / Error Reporting | 構造化ログ、例外の一覧 | A |
| Cloud Monitoring(稼働時間チェック、アラート) | 本番の API を5分ごとに呼び出し、失敗したらメールで通知する | B |
| 予算アラート | 想定外の課金を防ぐ | A |

#### CI/CD・チーム開発

| 技術 | 用途 | 優先度 |
|---|---|---|
| Git / GitHub(GitHub Flow、ブランチ保護、PR テンプレート) | 変更は必ず PR 経由 | A |
| GitHub Actions(CI) | RSpec、RuboCop、Brakeman、bundler-audit、Vitest、vue-tsc を PR ごとに実行 | A |
| GitHub Actions(CD)+ Workload Identity 連携 | main にマージすると、GitHub Actions が Cloud Run と Firebase Hosting に自動でデプロイする。GitHub Actions は、Google Cloud のサービスアカウントの鍵ファイルを持たず、デプロイのたびに、Google Cloud から短時間だけ有効な権限を借りる | A |
| GitHub Projects | Issue の状態と見積もりを見るボード | A |

#### 負荷・障害対策

| 技術 / 取り組み | 用途 | 優先度 |
|---|---|---|
| Cloud Run の設定(最小 / 最大インスタンス、同時実行数) | スケール時の挙動と、Cloud SQL の最大接続数との関係を説明できるようにする | A |
| インデックス設計、ページネーション、counter cache | 記事が増えても遅くならないこと | A |
| ヘルスチェック(`/up`) | Rails が起動しているかを確認する | B |

#### AI 活用

| 技術 / 取り組み | 用途 | 優先度 |
|---|---|---|
| Claude Code | 設計の壁打ち、実装、レビュー | A |
| CLAUDE.md(プロジェクト用) | 設計方針・コーディング規約を AI と共有 | A |
| AI 利用ガイドライン(`docs/ai-guideline.md`) | 機密情報(鍵、`.env`、本番データ、個人情報)を AI に渡さないルール | A |
| Claude Code の permissions 設定 | `.env` や `config/master.key` を読めないように deny する(ルールを仕組みで守る) | A |

### 今後導入予定

まだ入れていない技術と取り組み。フェーズの内容は [docs/roadmap.md](docs/roadmap.md) にある。

| フェーズ | 技術 / 取り組み | 用途 | 優先度 |
|---|---|---|---|
| 4 | Cloud Monitoring(レイテンシ・エラー率) | 応答の遅れとエラーの増加を、アラートで通知する | B |
| 4 | k6 | 負荷試験(記事一覧・検索 API) | B |
| 4 | 障害対応手順書(runbook) | 「DB に繋がらない」「エラー率が上がった」ときの確認手順 | B |
| 4 | Bullet | N+1 の検出 | B |
| 4 | Rack::Attack | レート制限(連投・総当たり対策) | B |
| 4 | SIGTERM 時の終了処理 | Cloud Run の入れ替え時にリクエストを落とさない | B |
| 4 | Dependabot | 依存ライブラリの更新 | B |
| 4 | ESLint / Prettier | 静的解析、整形 | B |
| 5 | Active Storage + Cloud Storage | 記事のサムネイル画像と、その保存先 | A |
| 5 | Cloud Firestore | 記事へのコメントやリアクションなど、リアルタイム反映したい部分 | A |
| 5 | Firestore セキュリティルール + ルールのテスト | 本人以外が書き込めないことをテストで保証 | A |
| 5 | Firebase Emulator Suite | ローカル開発、CI でのルールテスト | A |
| 未定 | カスタムコマンド / スキル | PR 作成、レビュー観点チェックなど、繰り返す作業の定型化 | B |
| 未定 | Solid Queue または Cloud Tasks | 非同期処理(画像処理、通知など) | C |
| 未定 | Cloud Trace | 遅いリクエストの原因調査 | C |
| 未定 | Terraform | Google Cloud のインフラのコード化 | C |

## ディレクトリ構成

主なものだけを載せる。

```
.
├── api/                        # Rails API
│   ├── app/
│   │   ├── controllers/
│   │   │   ├── api/            # 記事、ブックマーク、ログイン中の会員の API
│   │   │   └── concerns/       # 認証、記事一覧のレスポンスの共通処理
│   │   ├── lib/                # Firebase の ID トークンの検証
│   │   └── models/             # 会員、記事、タグ、ブックマーク
│   ├── db/                     # マイグレーション、サンプルデータ
│   ├── lib/
│   │   ├── cloud_logging/      # 構造化ログ、Error Reporting への連携
│   │   └── tasks/              # 計測用の記事を入れる rake タスク
│   ├── script/performance/     # 計測用の SQL
│   └── spec/                   # RSpec
│
├── web/                        # Vue 3 SPA
│   └── src/                    # テスト(Vitest)は、各ディレクトリの __tests__/ に置く
│       ├── api/                # Rails API の呼び出し
│       ├── components/         # アイコンなどの部品
│       ├── router/             # 画面の URL
│       ├── stores/             # ログイン状態の管理(Pinia)
│       ├── utils/              # 共通の関数
│       └── views/              # 画面(一覧、詳細、投稿、編集、ブックマーク)
│
├── docs/
│   ├── adr/                    # 技術選定・設計判断の記録
│   ├── measurements/           # 性能の計測の記録
│   ├── notes/                  # 学習ノート、ERD
│   ├── specs/                  # タスクごとの仕様書
│   └── sprints/                # スプリントの記録(2026-12-04 まで)
│
├── .github/
│   ├── workflows/              # CI(ci.yml)、自動デプロイ(deploy.yml)
│   └── pull_request_template.md
├── .claude/                    # Claude Code の設定(秘密情報のファイルを読ませない)
├── compose.yaml                # ローカル開発環境(Docker Compose)
├── firebase.json               # Firebase Hosting の設定
└── CLAUDE.md                   # Claude Code への作業ルール
```

## ドキュメント

| 文書 | 役割 |
|---|---|
| [docs/principles.md](docs/principles.md) | 目的、優先順位、非目標などの変えない前提 |
| [docs/development-flow.md](docs/development-flow.md) | 仕様駆動開発(SDD)と GitHub の進め方、仕様書の書き方 |
| [docs/architecture.md](docs/architecture.md) | 今の全体像(機能一覧、構成、画面と API、データモデル) |
| [docs/notes/erd.md](docs/notes/erd.md) | ERD(テーブルと関連の図) |
| [docs/roadmap.md](docs/roadmap.md) | フェーズと、その順番・目標 |
| [docs/adr/](docs/adr/) | 技術選定・設計判断の記録 |
| [docs/specs/](docs/specs/) | タスクごとの仕様書 |
| [docs/sprints/](docs/sprints/) | スプリントの計画とふりかえり(2026-12-04 にやめるまでの記録。[ADR 0013](docs/adr/0013-stop-sprints.md)) |
| [docs/notes/](docs/notes/) | ADR を書く前の判断材料、技術の解説 |
| [docs/ai-guideline.md](docs/ai-guideline.md) | AI に渡さない情報の線引き |
| [CLAUDE.md](CLAUDE.md) | Claude Code への作業ルール |

## ローカル開発

- Rails、Vue、PostgreSQL を Docker で動かす([ADR 0002](docs/adr/0002-local-dev-on-docker.md))
- 必要なのは Docker Desktop だけ。Mac に Ruby、Node、PostgreSQL を入れる必要はない
- コマンドはリポジトリ直下で実行する

### 初回の準備

#### 1. Firebase の開発用のプロジェクトを作る

ローカルでも、本物の Firebase で Google ログインする([ADR 0004](docs/adr/0004-local-firebase-auth.md))。無料の Spark プランで使える。Firebase のコンソール(<https://console.firebase.google.com/>)で、次を行う。

1. プロジェクトを作る。名前は自由(例:`knowledge-library-dev`)。途中で聞かれる Gemini と Google アナリティクスは、どちらも使わない。
2. 「Authentication」を開いて始め、「ログイン方法」(英語の画面では「Sign-in method」)のログインプロバイダで「Google」を有効にする。プロジェクトのサポートメールには、自分のメールアドレスを選ぶ。
3. 「プロジェクトの設定」の「マイアプリ」で、ウェブアプリ(`</>`)を追加する。Firebase Hosting は設定しない。
4. 表示された `firebaseConfig` の `projectId`、`apiKey`、`authDomain`、`appId` を控える。

#### 2. `.env` を書く

リポジトリ直下に `.env` を作り、控えた値を書く。`.env` は Git の管理から外してあり、コミットされない。

```bash
cp .env.example .env
```

`.env` の中身は次のとおり。`<...>` を、`firebaseConfig` の同じ名前の値に置き換える。

```dotenv
FIREBASE_PROJECT_ID=<projectId>
VITE_FIREBASE_API_KEY=<apiKey>
VITE_FIREBASE_AUTH_DOMAIN=<authDomain>
VITE_FIREBASE_APP_ID=<appId>
```

Docker Compose が `.env` を読み、api と web のコンテナに渡す。あとで `.env` を書き換えたときは、`docker compose up -d` でコンテナを作り直す。

#### 3. イメージと DB を用意する

```bash
docker compose build                              # イメージを作る
docker compose run --rm api bin/rails db:prepare  # 開発用とテスト用の DB を作る
docker compose run --rm web npm ci                # web/node_modules を作る
```

### 起動と停止

```bash
docker compose up -d        # 起動する。http://localhost:3000/up が 200 を返し、http://localhost:5173 に Vue の画面が出れば OK
docker compose logs -f api  # ログを見る(Ctrl+C で抜ける)。Vue のログは web
docker compose down         # 停止する。DB のデータは残る
```

### テスト・静的解析・よく使うコマンド

| やること | 起動中(`docker compose up -d` の後) | 起動していないとき |
|---|---|---|
| テスト | `docker compose exec api bundle exec rspec` | `docker compose run --rm api bundle exec rspec` |
| RuboCop | `docker compose exec api bin/rubocop` | `docker compose run --rm --no-deps api bin/rubocop` |
| Brakeman | `docker compose exec api bin/brakeman --no-pager` | `docker compose run --rm --no-deps api bin/brakeman --no-pager` |
| bundler-audit | `docker compose exec api bin/bundler-audit` | `docker compose run --rm --no-deps api bin/bundler-audit` |
| マイグレーション | `docker compose exec api bin/rails db:migrate` | `docker compose run --rm api bin/rails db:migrate` |
| サンプルの記事を入れる(seed)。DB のデータはすべて消える | `docker compose exec api bin/rails db:seed` | `docker compose run --rm api bin/rails db:seed` |
| Rails コンソール | `docker compose exec api bin/rails console` | `docker compose run --rm api bin/rails console` |
| テスト(Vue) | `docker compose exec web npm run test:unit -- --run` | `docker compose run --rm web npm run test:unit -- --run` |
| 型チェック(vue-tsc) | `docker compose exec web npm run type-check` | `docker compose run --rm web npm run type-check` |
| ビルド(Vue) | `docker compose exec web npm run build` | `docker compose run --rm web npm run build` |

- `exec` は、動いているコンテナの中で実行する。新しくコンテナを作らないので速い。
- `run --rm` は、そのコマンドのためだけにコンテナを作り、終わったら消す。api の場合は db も自動で起動する。
- `--no-deps` は、db を起動しない指定。DB を使わない静的解析に付けると速い。web は db を使わないので、付けなくてよい。
- 1つのファイルだけテストするときは、`rspec spec/requests/health_spec.rb` のようにファイル名を付ける。
- Vitest は、そのままだとファイルの変更を待ち続ける(監視モード)。`-- --run` を付けると、1回実行して終わる。ビルドの成果物は `web/dist` にできる。

### gem を追加する

```bash
# 1. api/Gemfile を編集する
docker compose run --rm --no-deps api bundle lock  # 2. api/Gemfile.lock を更新する
docker compose build api                           # 3. gem をイメージに入れる
```

`docker compose build` だけでは、イメージの中の `Gemfile.lock` しか更新されない。手順 2 で、リポジトリの `Gemfile.lock` を更新してからコミットする。

### npm のパッケージを追加する

```bash
docker compose run --rm web npm install パッケージ名  # package.json、package-lock.json、web/node_modules が更新される
```

- gem と違い、イメージは作り直さなくてよい。`web/node_modules` はイメージではなく、Mac の `web/` の中にあり、コンテナからはバインドマウントで見えるため。Mac から見える場所に置くのは、VS Code が型を読めるようにするため([docs/specs/006-vue-new.md](docs/specs/006-vue-new.md))。
- **npm は Mac で実行しない**。`web/node_modules` にはコンテナ(Linux)用のバイナリが入っているので、Mac で `npm install` すると中身が Mac 用に入れ替わり、コンテナの Vite が起動しなくなる。

### DB をクライアントで開く

DBeaver などの DB クライアントから、開発用の DB を開ける(`docker compose up -d` の後)。

| 項目 | 値 |
|---|---|
| Host | `localhost` |
| Port | `5432` |
| Database | `api_development`(テスト用は `api_test`) |
| Username | `postgres` |
| Password | `postgres` |

- Mac からだけ接続できる。`compose.yaml` で、`127.0.0.1` の 5432 番だけに開いているため。
- `compose.yaml` の `ports` を変えたときは、`docker compose up -d db` で db のコンテナを作り直す。データはボリュームに残る。

### DB を最初から作り直す

```bash
docker compose down -v                            # コンテナと一緒に DB のデータも消す
docker compose run --rm api bin/rails db:prepare  # DB を作り直す
```

### 困ったとき

- **「A server is already running」と出て api が起動しない**:前回の終了の仕方によって、`api/tmp/pids/server.pid` が残っている。このファイルを消してから、もう一度起動する。
- **様子がおかしいので、イメージを作り直したい**:`docker compose build --no-cache api`
- **web が「Cannot find module '@rolldown/binding-linux-arm64-gnu'」などで起動しない**:Mac で npm を実行して、`web/node_modules` が Mac 用になった可能性がある。`docker compose run --rm web npm ci` で入れ直す(`npm ci` は `node_modules` を消して、`package-lock.json` のとおりに入れ直す)。`package-lock.json` に差分が出ていたら、先に `git restore web/package-lock.json` で戻す。
- **docker compose の実行で「The "FIREBASE_PROJECT_ID" variable is not set」と警告が出る**:リポジトリ直下に `.env` がないか、キーが足りない。「初回の準備」の 2 を行う。
- **ログインのポップアップで「auth/unauthorized-domain」と出る**:Firebase のコンソールの「Authentication」の「設定」で、「承認済みドメイン」に `localhost` があるかを確かめる(初めから入っている)。
- **VS Code で、`.vue` や `.ts` の import に赤線が出る**:`web/node_modules` がまだない。`docker compose run --rm web npm ci` を実行する。それでも消えないときは、コマンドパレットの「Developer: Reload Window」で VS Code を読み込み直す。

## 費用の目安

- Firebase(Auth、Firestore、Hosting)、Cloud Run、Artifact Registry:無料枠の範囲に収まる見込み
- Cloud SQL:最小構成でも月 1,500 円前後(概算)。予算アラートを設定し、使わない期間は停止または削除する
