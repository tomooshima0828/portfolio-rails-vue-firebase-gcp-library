# Knowledge Library(仮)

会員がノウハウ記事を投稿・検索・ブックマークできる Web サービス。
Rails API + Vue 3 の SPA を、Firebase(認証・リアルタイム機能)と Google Cloud(実行基盤・運用)の上で動かす構成にしている。

> 作成中。フェーズ2(本番へのデプロイ)まで完了し、本番(https://knowledge-library-prod.web.app)でログインから記事の投稿・一覧まで動く。次はフェーズ3(記事機能をそろえる)。

## 目的

Rails エンジニア(業務委託・フルリモート)の案件で求められることが多い要件を、動くもので示すためのポートフォリオ。

## ドキュメント

| 文書 | 役割 |
|---|---|
| [docs/principles.md](docs/principles.md) | 目的、優先順位、非目標などの変えない前提 |
| [docs/development-flow.md](docs/development-flow.md) | 仕様駆動開発(SDD)と GitHub の進め方、仕様書の書き方 |
| [docs/architecture.md](docs/architecture.md) | 今の全体像(機能一覧、構成、画面と API、データモデル) |
| [docs/roadmap.md](docs/roadmap.md) | フェーズと、その順番・目標 |
| [docs/adr/](docs/adr/) | 技術選定・設計判断の記録 |
| [docs/specs/](docs/specs/) | タスクごとの仕様書 |
| [docs/sprints/](docs/sprints/) | スプリントの計画とふりかえり |
| [docs/notes/](docs/notes/) | ADR を書く前の判断材料、技術の解説 |
| [docs/ai-guideline.md](docs/ai-guideline.md) | AI に渡さない情報の線引き |
| [CLAUDE.md](CLAUDE.md) | Claude Code への作業ルール |

## ローカル開発

Rails、Vue、PostgreSQL を Docker で動かす([ADR 0002](docs/adr/0002-local-dev-on-docker.md))。必要なのは Docker Desktop だけで、Mac に Ruby、Node、PostgreSQL を入れる必要はない。コマンドはリポジトリ直下で実行する。

### 初回の準備

#### 1. Firebase の開発用のプロジェクトを作る

ローカルでも、本物の Firebase で Google ログインする([ADR 0004](docs/adr/0004-local-firebase-auth.md))。無料の Spark プランで使える。Firebase のコンソール(https://console.firebase.google.com/)で、次を行う。

1. プロジェクトを作る。名前は自由(例:`knowledge-library-dev`)。途中で聞かれる Gemini と Google アナリティクスは、どちらも使わない。
2. 「Authentication」を開いて始め、「ログイン方法」(英語の画面では「Sign-in method」)のログインプロバイダで「Google」を有効にする。プロジェクトのサポートメールには、自分のメールアドレスを選ぶ。
3. 「プロジェクトの設定」の「マイアプリ」で、ウェブアプリ(`</>`)を追加する。Firebase Hosting は設定しない。
4. 表示された `firebaseConfig` の `projectId`、`apiKey`、`authDomain`、`appId` を控える。

#### 2. `.env` を書く

リポジトリ直下に `.env` を作り、控えた値を書く。`.env` は Git の管理から外してあり、コミットされない。

```bash
cp .env.example .env
```

| `.env` のキー | `firebaseConfig` の値 |
|---|---|
| `FIREBASE_PROJECT_ID` | `projectId` |
| `VITE_FIREBASE_API_KEY` | `apiKey` |
| `VITE_FIREBASE_AUTH_DOMAIN` | `authDomain` |
| `VITE_FIREBASE_APP_ID` | `appId` |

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
| サンプルの記事を入れる(何度実行しても増えない。記事のタグは毎回 seed のとおりにそろえる) | `docker compose exec api bin/rails db:seed` | `docker compose run --rm api bin/rails db:seed` |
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

## 想定する要件と、このポートフォリオでの示し方

### 必須スキル

| 要件 | このリポジトリで示すこと |
|---|---|
| Firebase / Google Cloud を使った開発経験 | Firebase Auth のログインを Rails 側で検証、Firestore でリアルタイム機能、Rails を Cloud Run + Cloud SQL で本番運用 |
| Git / GitHub の操作経験 | GitHub Flow、Issue 起点の PR、PR テンプレート、ブランチ保護 |
| チーム開発経験(スクラムなど) | GitHub Projects でスプリントを回す(バックログ、見積もり、ふりかえりを docs に残す) |
| セキュリティの基礎知識 | ID トークン検証の自前実装、Firestore セキュリティルールとそのテスト、Secret Manager、最小権限の IAM、鍵ファイルを使わない CI デプロイ |
| Web サービスのインフラに関する知識 | Docker → Artifact Registry → Cloud Run、Cloud SQL、Cloud Storage、Firebase Hosting の構成図と、選んだ理由 |
| 大規模サービスの開発運用(負荷 / 障害対策) | 負荷試験、N+1 検出、インデックス設計、Cloud Run のスケール設定と DB 接続数の計算、監視とアラート、障害対応手順書 |
| Ruby on Rails での開発経験(3年以上) | 実務経験 + 本リポジトリのコード品質(テスト、静的解析、設計の説明) |
| AI を日常的に開発に取り入れている | Claude Code を使った開発フローを docs に記録 |
| 機密情報を扱う際の AI 利用ガイドライン | AI に渡さない情報の線引きと、それを仕組みで守る設定(後述) |

### 歓迎スキル

| 要件 | このリポジトリで示すこと |
|---|---|
| 大規模 Rails アプリの保守・改善 | 計測 → 改善 → 再計測の記録(改善前後の数値を残す) |
| リードエンジニア経験 | 設計判断の記録(ADR)、レビュー観点の明文化 |
| AI を活用した開発ワークフローの改善提案 | プロジェクト用の CLAUDE.md、カスタムコマンド / スキル、プロンプトの整備 |

## 技術一覧

優先度の意味:
- **A**:必須要件に直結。必ず入れる
- **B**:入れると説明に厚みが出る。A が終わったら入れる
- **C**:余力があれば

### バックエンド(Rails)

| 技術 | 用途 | 優先度 |
|---|---|---|
| Ruby 3.4 / Rails 8(API モード) | 記事・タグ・ブックマークの API | A |
| PostgreSQL | 本番は Cloud SQL、ローカルは Docker | A |
| jwt gem(Firebase ID トークンの検証を自前実装) | Firebase Auth のログインを Rails 側で受ける | A |
| Active Storage + Cloud Storage | 記事のサムネイル画像 | A |
| rack-cors | 使わない。本番は Firebase Hosting が、ローカルは Vite の開発サーバーが `/api` を転送するので、画面と API が同じオリジンになる([ADR 0008](docs/adr/0008-proxy-api-through-firebase-hosting.md)) | — |
| RSpec / FactoryBot | request spec 中心のテスト | A |
| RuboCop / Brakeman / bundler-audit | 静的解析、脆弱性チェック | A |
| Bullet | N+1 の検出 | B |
| Rack::Attack | レート制限(連投・総当たり対策) | B |
| pg_search など | 記事の全文検索 | B |
| Solid Queue または Cloud Tasks | 非同期処理(画像処理、通知など) | C |

### フロントエンド(Vue)

| 技術 | 用途 | 優先度 |
|---|---|---|
| Vue 3 / TypeScript / Vite | SPA 本体 | A |
| Vue Router / Pinia | 画面遷移、ログイン状態の管理 | A |
| Firebase JS SDK | ログイン、Firestore の読み書き | A |
| Vitest / vue-tsc | 単体テスト、型チェック | A |
| ESLint / Prettier | 静的解析、整形 | B |

### Firebase

| 技術 | 用途 | 優先度 |
|---|---|---|
| Firebase Authentication | Google ログイン。発行された ID トークンを Rails が検証する | A |
| Cloud Firestore | 記事へのコメントやリアクションなど、リアルタイム反映したい部分 | A |
| Firestore セキュリティルール + ルールのテスト | 本人以外が書き込めないことをテストで保証 | A |
| Firebase Emulator Suite | ローカル開発、CI でのルールテスト | A |
| Firebase Hosting | Vue の配信。`/api` は Cloud Run へ転送 | B |

### Google Cloud

| 技術 | 用途 | 優先度 |
|---|---|---|
| Cloud Run | Rails の実行基盤 | A |
| Artifact Registry | Docker イメージの置き場 | A |
| Cloud SQL for PostgreSQL | 本番 DB | A |
| Secret Manager | `RAILS_MASTER_KEY`、DB パスワードなど | A |
| Cloud Storage | Active Storage の保存先 | A |
| IAM(サービスアカウント、最小権限) | Cloud Run・CI それぞれに必要な権限だけを付与 | A |
| Cloud Logging / Error Reporting | 構造化ログ、例外の通知 | A |
| Cloud Monitoring | 稼働時間チェック、レイテンシ・エラー率のアラート | B |
| 予算アラート | 想定外の課金を防ぐ | A |
| Cloud Trace | 遅いリクエストの原因調査 | C |
| Terraform | 上記インフラのコード化 | C |

### CI/CD・チーム開発

| 技術 | 用途 | 優先度 |
|---|---|---|
| Git / GitHub(GitHub Flow、ブランチ保護、PR テンプレート) | 変更は必ず PR 経由 | A |
| GitHub Actions(CI) | RSpec、RuboCop、Brakeman、Vitest、vue-tsc、ルールテストを PR ごとに実行 | A |
| GitHub Actions(CD)+ Workload Identity 連携 | main へのマージで、サービスアカウントの鍵ファイルを使わずに Cloud Run と Firebase Hosting へデプロイ | A |
| GitHub Projects | スプリントのボード、バックログ | A |
| Dependabot | 依存ライブラリの更新 | B |

### 負荷・障害対策

| 技術 / 取り組み | 用途 | 優先度 |
|---|---|---|
| k6 | 負荷試験(記事一覧・検索 API) | B |
| Cloud Run の設定(最小 / 最大インスタンス、同時実行数) | スケール時の挙動と、Cloud SQL の最大接続数との関係を説明できるようにする | A |
| インデックス設計、ページネーション、counter cache | 記事が増えても遅くならないこと | A |
| ヘルスチェック(`/up`)、SIGTERM 時の終了処理 | Cloud Run の入れ替え時にリクエストを落とさない | B |
| 障害対応手順書(runbook) | 「DB に繋がらない」「エラー率が上がった」ときの確認手順 | B |

### AI 活用

| 技術 / 取り組み | 用途 | 優先度 |
|---|---|---|
| Claude Code | 設計の壁打ち、実装、レビュー | A |
| CLAUDE.md(プロジェクト用) | 設計方針・コーディング規約を AI と共有 | A |
| AI 利用ガイドライン(`docs/ai-guideline.md`) | 機密情報(鍵、`.env`、本番データ、個人情報)を AI に渡さないルール | A |
| Claude Code の permissions 設定 | `.env` や `config/master.key` を読めないように deny する(ルールを仕組みで守る) | A |
| カスタムコマンド / スキル | PR 作成、レビュー観点チェックなど、繰り返す作業の定型化 | B |

## 想定するディレクトリ構成

```
.
├── api/        # Rails API
├── web/        # Vue 3 SPA
├── firebase/   # firestore.rules、ルールのテスト
├── firebase.json  # Firebase CLI の設定(今は Firebase Hosting だけ)
├── infra/      # Cloud Run・Cloud SQL などの設定(余力があれば Terraform)
├── docs/       # 構成図、ADR、AI 利用ガイドライン、runbook、スプリントの記録
└── .github/    # GitHub Actions、PR テンプレート
```

## 費用の目安

- Firebase(Auth、Firestore、Hosting)、Cloud Run、Artifact Registry:無料枠の範囲に収まる見込み
- Cloud SQL:最小構成でも月 1,500 円前後(概算)。予算アラートを設定し、使わない期間は停止または削除する
