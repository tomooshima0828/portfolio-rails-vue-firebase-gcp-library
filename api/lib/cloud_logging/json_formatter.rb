require "json"
require "logger"

# 本番のログと例外を、Google Cloud の Cloud Logging に届く1行の JSON にするクラスをまとめる。
# 例外の1行は、Cloud Logging に保存された後、Google Cloud の Error Reporting が読む
module CloudLogging
  # 本番のログの書式。1回のログを、Cloud Logging が読める1行の JSON にする。
  # Cloud Run は、STDOUT に書かれた1行の JSON を、Cloud Logging の jsonPayload に入れる
  class JsonFormatter < ::Logger::Formatter
    # Rails(Ruby の Logger)のレベルの名前を、Cloud Logging の重大度(severity)の名前に置き換える
    SEVERITIES = {
      "DEBUG" => "DEBUG",
      "INFO" => "INFO",
      "WARN" => "WARNING",
      "ERROR" => "ERROR",
      "FATAL" => "CRITICAL",
      "ANY" => "DEFAULT"
    }.freeze

    # logger が、1回のログごとに呼ぶ。返した文字列が、そのまま STDOUT に書かれる
    def call(severity, time, _progname, msg)
      entry = {
        severity: SEVERITIES.fetch(severity, "DEFAULT"),
        time: time.iso8601(3),
        message: msg2str(msg)
      }

      # リクエスト ID を、メッセージの先頭から request_id の項目に移す
      #   変換前:"message":"[3f2a9c1e] Completed 200 OK"
      #   変換後:"message":"Completed 200 OK", "request_id":"3f2a9c1e"
      # current_tags と tags_text は Rails のメソッドで、logger を TaggedLogging で包んだときだけ使える。
      # そのため、current_tags が使えて、タグが付いているときだけ移す
      if respond_to?(:current_tags) && current_tags.any?
        # 先頭の "[3f2a9c1e] " を外す(tags_text は、この先頭の部分を返す)
        entry[:message] = entry[:message].delete_prefix(tags_text)
        # タグの配列 ["3f2a9c1e"] の配列の1つ目を入れる
        entry[:request_id] = current_tags.first
      end

      # ここには、2種類の改行が関わる。
      # - メッセージの中の改行(スタックトレースなど):JSON.generate が、\ と n の2文字に置き換える(エスケープ)。
      #   本物の改行ではなくなるため、ログは分かれない
      # - 下の行の最後の "\n":本物の改行。1回のログの終わりを示す
      # そのため、1回のログは1行のまま Cloud Logging に届く
      "#{JSON.generate(entry)}\n"
    end
  end
end
