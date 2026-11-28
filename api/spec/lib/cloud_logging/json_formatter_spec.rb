require "rails_helper"
# lib/cloud_logging は自動読み込み(autoload)の対象から外すため、require で読み込む
require Rails.root.join("lib/cloud_logging/json_formatter").to_s

# 本番のログの書式。1回のログを、Cloud Logging が読める1行の JSON にする
RSpec.describe CloudLogging::JsonFormatter do
  include ActiveSupport::Testing::TimeHelpers

  let(:output) { StringIO.new }
  # 本番(config/environments/production.rb)と同じく、TaggedLogging で包んだ logger に、この書式を使う
  let(:logger) do
    ActiveSupport::TaggedLogging.new(
      ActiveSupport::Logger.new(output).tap { |base| base.formatter = described_class.new }
    )
  end
  let(:lines) { output.string.lines }
  let(:entry) { JSON.parse(lines.first) }

  it "1回のログを、重大度・時刻・メッセージを持つ1行の JSON にする" do
    travel_to(Time.zone.parse("2026-11-27 10:00:00")) { logger.info("Completed 200 OK in 12ms") }

    expect(lines.size).to eq(1)
    expect(entry).to include("severity" => "INFO", "message" => "Completed 200 OK in 12ms")
    expect(Time.iso8601(entry["time"])).to eq(Time.zone.parse("2026-11-27 10:00:00"))
  end

  it "メッセージに改行が含まれていても、1行の JSON にする" do
    logger.error("1行目\n2行目")

    expect(lines.size).to eq(1)
    expect(entry["message"]).to eq("1行目\n2行目")
  end

  it "Rails のログのレベルを、Cloud Logging の重大度の名前に置き換える" do
    logger.warn("警告")
    logger.fatal("致命的")

    expect(lines.map { |line| JSON.parse(line)["severity"] }).to eq(%w[WARNING CRITICAL])
  end

  context "リクエストの処理中(リクエスト ID のタグが付いている間)" do
    it "リクエスト ID を request_id の項目に入れ、メッセージの先頭には付けない" do
      logger.tagged("3f2a9c1e") { logger.info("Started GET \"/api/articles\"") }

      expect(entry).to include("request_id" => "3f2a9c1e", "message" => "Started GET \"/api/articles\"")
    end
  end

  context "リクエストの処理の外(タグが付いていない間)" do
    it "request_id の項目を入れない" do
      logger.info("起動しました")

      expect(entry).not_to have_key("request_id")
    end
  end
end
