# ログとエラーを Cloud Logging と Error Reporting で見られるようにする

Issue: #34

## 目的

本番で問題が起きたときに、どのリクエストで何が起きたかを、Cloud Logging で探せるようにする。あわせて、処理されなかった例外を、Error Reporting で1つのエラーとして一覧できるようにする。

2026-11-27 の時点の Rails の本番のログは、次のとおり(`api/config/environments/production.rb`)。

| 項目 | 今の値 |
|---|---|
| 出力先 | STDOUT |
| 書式 | 普通の文字列。先頭にリクエスト ID が付く(`[リクエストID] Started GET ...`) |
| ログのレベル | `info`(`RAILS_LOG_LEVEL` がないため) |

Cloud Run は、STDOUT に出た1行を、Cloud Logging の1件のログにする。1行が JSON のときは `jsonPayload` に入り、`severity` の値がそのログの重大度になる。普通の文字列のときは `textPayload` に入る(Google の文書「Cloud Run の logging」)。そのため、今のログには、次の問題がある。

- **重大度で絞り込めない**。普通の文字列には重大度が付かないので、Cloud Logging で「エラー以上」に絞り込んでも、Rails のエラーのログが出てこない
- **リクエスト ID で絞り込みにくい**。リクエスト ID は文字列の一部なので、文字列の検索でしか探せない
- **例外が Error Reporting に出ない**。例外のログは、Error Reporting が読める形になっていない

## やること

- Rails の本番のログを、1行に1つの JSON で STDOUT に出すようにする。JSON には、重大度、メッセージ、リクエスト ID を入れる
- 処理されなかった例外を、Error Reporting が読める形の JSON で、1件のログとして出すようにする
- 本番で、Cloud Logging で重大度とリクエスト ID で絞り込めることと、Error Reporting に例外が表示されることを確認する
- `docs/production-setup.md` に、ログとエラーの見方の章を書く
- 判断を ADR 0010 に残し、仕組みを学習ノートにまとめる

Google Cloud の操作は、オーナーがコンソールで行う。Claude は、操作の前に手順と理由を説明し、操作の後に gcloud の読み取りだけのコマンドで結果を確認する。

## やらないこと

- gem(`lograge`、`google-cloud-error_reporting` など)を足すこと。理由は ADR 0010
- 1回のリクエストのログを1行にまとめること。Rails の初めのとおり、1回のリクエストで複数行のログを出す。リクエスト ID で絞り込めば、1回分をまとめて見られる
- アプリのログを、Cloud Run のリクエストのログ(Cloud Run 自身が出すログ)の下に入れ子で表示すること(`logging.googleapis.com/trace` を使う方法)。リクエスト ID で探せれば、今は足りる
- 開発環境とテスト環境のログの書式を変えること。手元では、今の読みやすい文字列のままにする
- Error Reporting の通知(新しいエラーが出たときのメールなど)を設定すること
- Vue(ブラウザ)で起きたエラーを集めること
- ログの保存期間を変えること(Cloud Logging の初めの値のまま)
- ログのレベルを変えること

## 完了条件

<!-- AC-1〜AC-4 は RSpec で確かめる。AC-5〜AC-7 は本番の確認で、マージの後の自動デプロイの後にしか確認できないため、結果を Issue #34 のコメントに記録する。Claude が gcloud の読み取りだけのコマンドで確認し、コンソールでの操作はオーナーが行う -->

- AC-1:ログの書式(formatter)は、1回のログを、改行を含まない1行の JSON にして出す。JSON は、重大度(`severity`)、メッセージ(`message`)、時刻(`time`)を持つ。メッセージに改行が含まれていても、1行の JSON になる
- AC-2:リクエストの処理中に出したログのとき、ログの書式は、リクエスト ID を、メッセージとは別の項目(`request_id`)に入れる。メッセージの先頭には、リクエスト ID を付けない
- AC-3:処理されなかった例外が Rails に報告されたとき、エラーの受け手のクラスは、Error Reporting の形の JSON を1行出す。JSON は、重大度 `ERROR`、`@type`(`type.googleapis.com/google.devtools.clouderrorreporting.v1beta1.ReportedErrorEvent`)、例外のクラス名とメッセージとスタックトレースを含む `message`、サービス名(`serviceContext.service` が `api`)、例外が起きた場所(`context.reportLocation`)を持つ
- AC-4:例外が処理済み(`handled: true`)として報告された場合、エラーの受け手のクラスは、何も出さない
- AC-5:この PR のマージで自動デプロイが実行された後、Cloud Logging でサービス `api` のログを見ると、Rails のログは `jsonPayload` に入り、重大度が付いている。`jsonPayload.request_id` で絞り込むと、1回のリクエストのログだけが表示される
- AC-6:ジョブ `migrate` を、引数を上書きして、テスト用の例外を報告するコマンドで実行したとき、Error Reporting に、その例外が1件のエラーとして表示される。表示されたエラーには、スタックトレースがある
- AC-7:AC-5、AC-6 の後、利用者が本番の URL(`https://knowledge-library-prod.web.app/`)を開くと、記事の一覧が表示される。会員はログインして記事を投稿できる

## 設計

### 変更するファイル

テストで確かめる AC-1〜AC-4 は、テストを先にコミットする。

1. `docs/specs/034-cloud-logging.md`:この仕様書
2. `docs/adr/0010-structured-logging-without-gems.md`:gem を足さず、Rails の仕組みだけでログを JSON にし、Error Reporting に届ける判断
3. `docs/notes/034-cloud-logging.html`:学習ノート。Rails が出した1行が、Cloud Run、Cloud Logging、Error Reporting にどう渡るかの図
4. `docs/notes/README.md`:学習ノートの一覧に、3 の行を足す
5. `api/spec/lib/cloud_logging/json_formatter_spec.rb`:AC-1、AC-2 のテスト
6. `api/lib/cloud_logging/json_formatter.rb`:ログの書式
7. `api/spec/lib/cloud_logging/error_subscriber_spec.rb`:AC-3、AC-4 のテスト
8. `api/lib/cloud_logging/error_subscriber.rb`:エラーの受け手のクラス
9. `api/config/application.rb`:`lib/cloud_logging` を、自動読み込み(autoload)の対象から外す
10. `api/config/environments/production.rb`:6 をログの書式に使い、8 を Rails のエラーの報告の受け手に登録する
11. (ファイルではない操作)マージ → 自動デプロイ → AC-5〜AC-7 の確認。結果を Issue #34 のコメントに記録する
12. `docs/production-setup.md`:「ログとエラーの見方」の章。11 で実際に使った絞り込みの条件と、確認の手順を書く。マージの後に、別の PR(`docs/` のブランチ)で行う

### ログの形

通常のログ(AC-1、AC-2)。実際は1行で出る。

```json
{"severity":"INFO","time":"2026-11-27T10:00:00.123+09:00","message":"Completed 200 OK in 12ms","request_id":"3f2a..."}
```

処理されなかった例外(AC-3)。実際は1行で出る。

```json
{
  "severity": "ERROR",
  "@type": "type.googleapis.com/google.devtools.clouderrorreporting.v1beta1.ReportedErrorEvent",
  "message": "RuntimeError: メッセージ\n/rails/app/controllers/...:10:in '...'\n...",
  "serviceContext": { "service": "api" },
  "context": { "reportLocation": { "filePath": "/rails/app/controllers/...", "lineNumber": 10, "functionName": "..." } }
}
```

### 判断したこと

- **gem を足さない**。理由は ADR 0010
- **ログの書式は、Rails の `TaggedLogging` と組み合わせる**。Rails は、リクエストの処理中、ログに「タグ」としてリクエスト ID を付ける(`config.log_tags = [ :request_id ]`)。タグは初め、メッセージの先頭に文字列で付くので、書式の側でタグを取り出して `request_id` の項目に入れ、メッセージからは外す
- **例外は、Rails のエラーの報告の仕組み(`Rails.error`)から受け取る**。Rails 8.1 は、リクエストの処理中に処理されなかった例外を、`Rails.error` に `handled: false` で報告する(`ActionDispatch::Executor`)。受け手を1つ登録すれば、コントローラーごとに `rescue` を書かなくて済む
- **Error Reporting の形は、`@type` を指定して出す**。Error Reporting は、`@type` が `ReportedErrorEvent` のログを、必ずエラーとして扱う。`@type` がないと、`message` の中のスタックトレースが、Error Reporting が読める形式のときだけエラーとして扱われ、拾われるかどうかが、スタックトレースの書き方に左右される(Google の文書「Format errors in logs」)。スタックトレースが読めなくても場所が分かるように、`context.reportLocation` も入れる
- **エラーの受け手のクラスは、`Rails.logger` を通さず、STDOUT に直接 JSON を書く**。`Rails.logger` を通すと、タグを付ける処理が、メッセージを文字列に変えてしまい、`@type` などの項目を JSON の項目として出せないため
- **処理済みの例外は出さない**。`Rails.error.handle` などで、コードが自分で処理した例外は、エラーとして一覧に出す必要がない。Error Reporting には、直すべきエラーだけを並べる
- **2つのクラスは `lib/cloud_logging/` に置き、自動読み込みの対象から外す**。ログの書式は、`production.rb` の設定の中で使う。設定を読み込んでいる最中は、自動読み込みの仕組みがまだ準備できていないので、`require` で読み込む。Rails の文書(「Autoloading and Reloading Constants」)は、起動中に使う `lib` のファイルを、自動読み込みの対象から外すように勧めている
- **本番だけで使う**。手元の開発とテストでは、今の文字列のログのままにする。JSON は、人が直接読むには読みにくいため
- **本番での Error Reporting の確認は、ジョブ `migrate` で行う**(AC-6)。リクエストで例外を起こすには、確認のためだけのルートを足すか、DB を止める必要がある。どちらも、利用者に影響が出る恐れがある。ジョブ `migrate` はサービス `api` と同じイメージと設定で動くので、引数を `bin/rails runner` に上書きして `Rails.error.report` を呼べば、同じエラーの受け手のクラスを通る。Error Reporting は、Cloud Run のジョブのログも読む
- **権限は足さない**。STDOUT のログは、Cloud Run 自身が Cloud Logging に送る。Error Reporting は、Cloud Logging のログを読んでエラーを作る。サービスアカウント `api-runtime` が、ログやエラーを書く権限を持つ必要はない
- **同じ例外が2件にならないかを確認する**。Rails は、処理されなかった例外を、エラーの報告とは別に、`FATAL` のログとしても出す(`ActionDispatch::DebugExceptions`)。このログのスタックトレースを Error Reporting が読めると、1回の例外が2件に数えられる。AC-6 のジョブはリクエストを通らないので、この確認には使えない。本番のリクエストで初めて例外が起きたときに件数を見て、2件になっていたら、新しい Issue で対処する
