require "json"

module CloudLogging
  # Rails.error に登録する、エラーの受け手。
  # 処理されなかった例外を、Google Cloud の Error Reporting が読める1行の JSON にして、STDOUT に直接書く。
  # Rails.logger を通さないのは、logger を通すと、書式のクラス(JsonFormatter)が、
  # この1行を message の項目の中に文字列として入れてしまい、Error Reporting が読めなくなるため
  class ErrorSubscriber
    # この値を @type に入れると、Error Reporting は、そのログを必ずエラーとして扱う
    REPORTED_ERROR_EVENT = "type.googleapis.com/google.devtools.clouderrorreporting.v1beta1.ReportedErrorEvent".freeze
    # Error Reporting で、エラーを分けて表示するときのサービスの名前
    SERVICE = "api".freeze

    # output は、書き出す先。本番は STDOUT、テストでは StringIO を渡す
    def initialize(output = $stdout)
      @output = output
    end

    # Rails.error が、例外が報告されるたびに呼ぶ。名前と引数は、Rails が決めた約束
    def report(error, handled:, severity:, context:, source: nil)
      # 処理済みの例外は、コードが自分で扱ったものなので、エラーとして書かない
      return if handled

      entry = {
        severity: "ERROR",
        "@type": REPORTED_ERROR_EVENT,
        # 「クラス名: メッセージ」の後に、スタックトレースを1行ずつ続ける
        message: [ "#{error.class}: #{error.message}", *error.backtrace ].join("\n"),
        serviceContext: { service: SERVICE }
      }

      # スタックトレースの1行目(例外が起きた場所)を、ファイル、行、メソッドに分けて入れる
      location = error.backtrace_locations&.first
      if location
        entry[:context] = {
          reportLocation: { filePath: location.path, lineNumber: location.lineno, functionName: location.label }
        }
      end

      @output.write("#{JSON.generate(entry)}\n")
      # 書いた1行をメモリにためず、すぐに送り出す
      @output.flush
    end
  end
end
