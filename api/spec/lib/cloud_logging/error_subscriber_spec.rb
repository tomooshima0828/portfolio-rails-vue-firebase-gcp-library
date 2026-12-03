require "rails_helper"
# lib/cloud_logging は自動読み込み(autoload)の対象から外すため、require で読み込む
require Rails.root.join("lib/cloud_logging/error_subscriber").to_s

# Rails.error に登録する、エラーの受け手。処理されなかった例外を、Error Reporting が読める1行の JSON にして書く
RSpec.describe CloudLogging::ErrorSubscriber do
  # STDOUT の代わりに、メモリ上の出口に書かせて、書かれた中身を確かめる
  let(:output) { StringIO.new }
  let(:subscriber) { described_class.new(output) }
  let(:lines) { output.string.lines }
  let(:entry) { JSON.parse(lines.first) }

  # テストの中で実際に raise して、スタックトレースの付いた例外を作る
  def raise_error_here
    raise "記事を保存できません"
  rescue => e
    e
  end

  let(:error) { raise_error_here }

  context "処理されなかった例外のとき" do
    before do
      subscriber.report(error, handled: false, severity: :error, context: {}, source: "application.action_dispatch")
    end

    it "Error Reporting がエラーとして扱う形の、1行の JSON を書く" do
      expect(lines.size).to eq(1)
      expect(entry).to include(
        "severity" => "ERROR",
        "@type" => "type.googleapis.com/google.devtools.clouderrorreporting.v1beta1.ReportedErrorEvent"
      )
    end

    it "メッセージ・サービスの名前・例外が起きた場所を入れる" do
      expect(entry["message"]).to start_with("RuntimeError: 記事を保存できません\n")
      expect(entry["message"]).to include("error_subscriber_spec.rb")
      expect(entry["serviceContext"]).to eq("service" => "api")
      expect(entry.dig("context", "reportLocation")).to include(
        "filePath" => end_with("error_subscriber_spec.rb"),
        "lineNumber" => be_a(Integer),
        "functionName" => include("raise_error_here")
      )
    end
  end

  context "処理済みの例外のとき" do
    it "何も書かない" do
      subscriber.report(error, handled: true, severity: :warning, context: {}, source: "application")

      expect(output.string).to be_empty
    end
  end
end
