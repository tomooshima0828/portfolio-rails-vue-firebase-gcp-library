require "rails_helper"

# db/seeds.rb のサンプルの会員と記事。
# テスト用の DB は seeds: false で seed を自動では入れないので、ここで明示的に読み込む(bin/rails db:seed と同じメソッド)
RSpec.describe "サンプルの記事(db/seeds.rb)" do
  let(:sample_member) { Member.find_by!(firebase_uid: "sample-member") }

  it "サンプルの会員を1人と、その会員の記事を45件作る" do
    Rails.application.load_seed

    expect(Member.where(firebase_uid: "sample-member").count).to eq(1)
    expect(sample_member.articles.count).to eq(45)
  end

  it "2回実行しても、会員は1人、記事は45件のままで、増えない" do
    Rails.application.load_seed
    Rails.application.load_seed

    expect(Member.where(firebase_uid: "sample-member").count).to eq(1)
    expect(sample_member.articles.count).to eq(45)
  end

  # 一覧の抜粋が「…」で切れる記事と、切れない記事の両方を、画面で確かめられるようにする
  it "本文が100文字を超える記事と、100文字以下の記事の両方がある" do
    Rails.application.load_seed

    lengths = sample_member.articles.map { |article| article.body.length }
    expect(lengths).to include(be > 100)
    expect(lengths).to include(be <= 100)
  end
end
