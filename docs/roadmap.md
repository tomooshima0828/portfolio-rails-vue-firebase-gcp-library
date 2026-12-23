# ロードマップ(Roadmap)

フェーズと、その順番・目標を置く。各フェーズは GitHub の Milestone に対応し、フェーズ名をそのまま Milestone 名にする。
タスクの一覧はここに書かず、Issue だけで管理する。機能と構成は [architecture.md](architecture.md)、使う技術と優先度は [README.md](../README.md) にある。

順番の考え方:小さく動かす → 早く本番に出す → 記事機能をそろえる → 運用・負荷対策 → 残りの機能。
本番へのデプロイを早めに行うのは、想定する必須要件(Firebase / Google Cloud、セキュリティ、インフラ)を早く示し、インフラの問題を早く見つけるため。

2026-12-23 に、フェーズ4とフェーズ5の順番を入れ替えた。想定する必須要件のうち、「大規模サービスの開発運用(負荷 / 障害対策)」を示すものが少なく、機能を増やすより先に補うため。過去の仕様書・ADR・学習ノートのフェーズ番号は、書いた時点のまま直さない(「フェーズ4の Firestore」は今のフェーズ5、「フェーズ5の監視や負荷試験」は今のフェーズ4にあたる)。

## フェーズ1:縦一本を動かす(ローカル)+ CI

- 状態:完了(2026-11-09)
- 目標:Google ログイン(Firebase Auth)→ ID トークンを Rails が検証 → 記事を1件投稿 → 一覧で表示、がローカルで動く
- 範囲:Firebase Auth、Rails API、Vue 3、PostgreSQL(Docker)、GitHub Actions の CI(RSpec、RuboCop、Brakeman、bundler-audit、Vitest、vue-tsc)、GitHub Projects(スプリントのボード)
- 完了の目安:縦一本が手動確認で通る。PR ごとに CI が動き、Ruleset で CI の成功を必須にしている。Issue を GitHub Projects のボードで管理し、スプリントの記録を docs に残し始めている

GitHub Projects は、必須要件「チーム開発経験」を示す手段なので、最初のフェーズから使う。スプリントの記録は途中から始めると、チームのやり方で進めてきたことを示しにくいため。
スプリントは、2026-12-04 にやめた。今は、フェーズと Issue で進める([ADR 0013](adr/0013-stop-sprints.md))。

## フェーズ2:本番にデプロイする

- 状態:完了(2026-12-04)
- 目標:フェーズ1の縦一本が、本番(Google Cloud / Firebase)で動く
- 範囲:Cloud Run、Artifact Registry、Cloud SQL、Secret Manager、IAM(最小権限)、GitHub Actions の CD(Workload Identity 連携)、Cloud Logging / Error Reporting、予算アラート、Cloud Run のスケール設定、Vue の配信(Firebase Hosting)
- 完了の目安:`main` へのマージで自動デプロイされ、本番でログインから一覧表示まで通る。予算アラートを設定している。Cloud Run のスケール設定と Cloud SQL の最大接続数の関係を docs に残している

Firebase Hosting は優先度 B だが、本番で Vue を配る場所が必要なので、例外としてこのフェーズに入れる。
`/api` を Firebase Hosting から Cloud Run へ転送するか、ブラウザから Cloud Run を直接呼ぶかは、このフェーズのタスクで ADR に残して決める。判断材料は [docs/notes/vue-production-hosting.html](notes/vue-production-hosting.html)。

このフェーズから Cloud SQL の課金が始まる。使わない期間は停止または削除する。

## フェーズ3:記事機能をそろえる

- 状態:完了(2026-12-23)。サムネイル画像(Issue #60)は、フェーズ5に移した
- 目標:題材の中心である投稿・検索・ブックマークがそろい、記事が増えても遅くならない
- 範囲:記事の編集・削除、タグ、検索、ブックマーク、ページネーション、インデックス設計、counter cache、画面の見た目
- 完了の目安:architecture.md の機能一覧のうち、サムネイル画像とコメント・リアクション以外が実装済みになる。記事を大量に入れた状態で一覧・検索を計測し、改善前後の数値を docs に残している([計測の記録](measurements/061-articles-index.md))

検索の方式は、`ILIKE` の部分一致に決めた([ADR 0011](adr/0011-search-articles-with-ilike.md))。

## フェーズ4:運用・負荷対策

- 状態:これから始める
- 目標:負荷と障害への備えを、計測の数値と手順書で示す
- 範囲:Cloud Monitoring(稼働時間チェック、アラート)、k6 による負荷試験、runbook、Bullet、Rack::Attack、ヘルスチェックと SIGTERM 時の終了処理、その他の優先度 B(Dependabot、ESLint / Prettier)
- 完了の目安:負荷試験の改善前後の数値と、runbook を docs に残している

## フェーズ5:残りの機能(Issue #60、Firestore)

- 状態:未着手
- 目標:記事にサムネイル画像を付けられる。記事へのコメントとリアクションがリアルタイムに反映され、本人以外が書き込めないことをテストで保証している
- 範囲:サムネイル画像(Issue #60。Active Storage + Cloud Storage)、Cloud Firestore、Firestore セキュリティルール、ルールのテスト、Firebase Emulator Suite(CI でも使う)
- 完了の目安:ルールのテストが CI で動く。architecture.md の機能一覧がすべて実装済みになる

## その後:優先度 C(余力があれば)

Solid Queue または Cloud Tasks、Cloud Trace、Terraform。
