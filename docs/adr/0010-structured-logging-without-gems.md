# 0010. 本番のログは、gem を足さず、Rails の仕組みだけで1行の JSON にし、Error Reporting に届ける

- 日付:2026-11-27
- 状態:採用

## 背景

Issue #34 で、本番の Rails のログを Cloud Logging で探しやすくし、処理されなかった例外を Error Reporting で一覧できるようにする([仕様書 034](../specs/034-cloud-logging.md))。今の Rails は、ログを普通の文字列で STDOUT に書いている。Cloud Logging は普通の文字列を `textPayload` に入れるため、重大度やリクエスト ID で絞り込めず、例外は Error Reporting に出ない。

この ADR では、次の2つを決める。

- **判断1**:ログを JSON にする方法
- **判断2**:例外を Error Reporting に届ける方法

用語は、学習ノート [docs/notes/034-cloud-logging.html](../notes/034-cloud-logging.html) の5章(用語集)にそろえる。

- **formatter(ログの書式)**:Rails の logger が、1回分のログを、実際に書く文字列に変えるときに使うオブジェクト
- **`Rails.error`(エラーの報告の仕組み)**:例外を、登録された受け手(subscriber)に知らせる、Rails の仕組み。Rails 8.1 は、リクエストの処理中に処理されなかった例外を、`Rails.error` に `handled: false` で報告する
- **`@type`**:JSON のログの項目。値を `ReportedErrorEvent` の型にすると、Error Reporting は、そのログを必ずエラーとして扱う

## 選択肢

### 判断1:ログを JSON にする方法

2つの選択肢の違いは、1回のリクエストのログを1行にまとめるかどうかである。

| 選択肢 | 内容 |
|---|---|
| 【自前の formatter】 | 1回分のログを1行の JSON にする formatter を、私たちが書く(`api/lib/cloud_logging/json_formatter.rb`)。Rails が書くログは、初めのとおり、1回のリクエストで複数行になる |
| 【lograge】 | gem `lograge` を入れ、1回のリクエストのログ(「Started …」「Processing …」「Completed …」)を、1行の JSON にまとめる |

| | 【自前の formatter】 | 【lograge】 |
|---|---|---|
| 1回のリクエストのログ | 複数行(リクエスト ID でまとめて見る) | 1行 |
| リクエスト以外のログ(`Rails.logger.info` で書いたもの) | JSON になる | 普通の文字列のまま。JSON にするには、別に formatter が必要 |
| 足す gem | なし | `lograge` |
| 書くコード | formatter のクラス1つ(30行程度の見込み) | `lograge` の設定 |

### 判断2:例外を Error Reporting に届ける方法

2つの選択肢の違いは、例外を Cloud Logging のログを通して届けるか、Rails から Error Reporting の API に直接送るかである。

| 選択肢 | 内容 |
|---|---|
| 【ログ経由】 | `Rails.error` に受け手のクラスを登録する(`api/lib/cloud_logging/error_subscriber.rb`)。受け手は、`@type` を付けた Error Reporting の形の JSON を STDOUT に書く。Error Reporting は、Cloud Logging に保存されたログを読んで、エラーとしてまとめる |
| 【API 直送】 | gem `google-cloud-error_reporting` を入れ、Rails が、例外を Error Reporting の API に直接送る |

| | 【ログ経由】 | 【API 直送】 |
|---|---|---|
| 足す gem | なし | `google-cloud-error_reporting`。依存する gem に、通信のための `grpc` などが含まれる |
| サービスアカウント `api-runtime` の権限 | 変わらない | Error Reporting にエラーを書き込むロールを足す |
| Rails から外部への通信 | 増えない(STDOUT に書くだけ) | 例外が起きるたびに、Error Reporting の API を呼ぶ |
| 書くコード | 受け手のクラス1つ。Error Reporting の形の JSON を自分で組み立てる | gem の設定 |

## 決定

- **判断1**:【自前の formatter】を採用する
- **判断2**:【ログ経由】を採用する

どちらも、本番の環境だけで使う。手元の開発とテストのログは、今の普通の文字列のままにする。

## 理由

### 判断1

- **【lograge】を入れても、formatter は必要になる**。`lograge` がまとめるのは、リクエストのログだけである。`api/app/controllers/concerns/firebase_authenticatable.rb` の「401 を返します」のように、`Rails.logger` で書いたログは、普通の文字列のまま残る。すべてのログを重大度で絞り込めるようにするには、【lograge】を選んでも、1行の JSON を書く formatter を別に用意することになる。
- **【自前の formatter】は、それだけで、logger を通るすべてのログを JSON にできる**。logger を通るログは、どれも formatter を通るためである。リクエスト ID は、Rails の `TaggedLogging` がタグとして付けた値を、formatter が取り出して `request_id` の項目に入れる。
- **オーナーが全行を理解できる**。[principles.md](../principles.md) の方針どおり、実装の理解を優先する。formatter は30行程度の見込みで、入力(重大度、時刻、メッセージ、タグ)と出力(1行の JSON)が決まっているため、RSpec で確認できる。
- **1回のリクエストのログが複数行になる損は小さい**。リクエスト ID で絞り込めば、1回分のログがそろう。ログの量は、1行にまとめた場合より多くなるが、今のアクセス数では問題にならない見込みである。

まとめると、【自前の formatter】は、1回のリクエストのログが複数行になることを受け入れる代わりに、gem を足さず、すべてのログを1つのクラスで JSON にできる。

### 判断2

- **【API 直送】は、権限と通信を増やす**。Issue #30 で、サービスアカウント `api-runtime` の権限を、必要なものだけに絞った([仕様書 030](../specs/030-cloud-run-deploy.md))。【API 直送】では、Error Reporting にエラーを書き込むロールを足すことになる。また、例外が起きるたびに、Rails が Error Reporting の API を呼ぶ。API の呼び出しが遅い、または失敗するときの扱いも、考える必要が出てくる。
- **【API 直送】の gem は大きい**。`google-cloud-error_reporting` は、通信のために `grpc` などに依存する。イメージが大きくなり、ビルドに時間がかかる。手元の Mac(arm64)で本番用(amd64)のイメージを作るときの、ネイティブ拡張のビルドも気にする必要がある。
- **【ログ経由】は、権限も通信も増やさない**。受け手は STDOUT に書くだけで、そこから先は Cloud Run と Cloud Logging が運ぶ。Cloud Logging のログからエラーを見つける方法は、Error Reporting の文書(「Format errors in logs」)が案内している、正式な方法である。
- **`@type` を付ければ、拾われるかどうかが、スタックトレースの書き方に左右されない**。`@type` を付けない場合、Error Reporting は、メッセージの中に読める形式のスタックトレースがあるときだけ、エラーとして扱う。`@type` を付ければ、必ずエラーとして扱われる。スタックトレースが読めなかったときのために、例外が起きた場所(`context.reportLocation`)も入れる。
- **損は、ログの形を自分で組み立てること**。Error Reporting の形(`@type`、`serviceContext`、`context.reportLocation`)を、受け手のクラスで組み立てる。形が正しいかは RSpec で確認し、本番で Error Reporting に表示されるかは、マージの後に確認する(仕様書 034 の AC-6)。

まとめると、【ログ経由】は、Error Reporting の形を自分で組み立てる手間を受け入れる代わりに、gem、権限、外部への通信を増やさずに済む。

## 見直すとき

- 1回のリクエストのログが多すぎて、ログ エクスプローラで読みにくくなったとき、または Cloud Logging の料金が無料の範囲を超えそうになったとき。判断1の【lograge】を見直す
- Error Reporting に、同じ例外が2件ずつ数えられたとき。Rails の `ActionDispatch::DebugExceptions` が書く FATAL のログも、エラーとして拾われている可能性がある(仕様書 034 の「同じ例外が2件にならないかを確認する」)
- Cloud Run 以外の場所(STDOUT が Cloud Logging に届かない場所)で Rails を動かすことになったとき。判断2の【ログ経由】は、Cloud Run が STDOUT を Cloud Logging に送ることを前提にしている

## 訂正

- 2026-12-01:判断1の比較と理由から、「ジョブ `migrate` のログ」を外した。ジョブ `migrate` が表示するマイグレーションの経過(`== CreateArticles: migrating ===` など)は、logger を通らず、Rails が `puts` で STDOUT に直接書く。そのため、【自前の formatter】と【lograge】のどちらでも JSON にならない。判断は変わらない
