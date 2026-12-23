require "rails_helper"

# db/seeds.rb。データをすべて消し、開発の日記(db/seeds/development_log.yml)を、サンプルの会員の記事として作り直す。
# テスト用の DB は seeds: false で seed を自動では入れないので、ここで明示的に読み込む(bin/rails db:seed と同じメソッド)
RSpec.describe "サンプルの記事(db/seeds.rb)" do
  # 番号を付けた後のタイトル(["1. 仕様書を先に…", "2. AI に…", …])。
  # 記事の件数はここから数える。日記を書き足しても、テストを直さなくて済むようにするため
  let(:log_titles) do
    entries = YAML.safe_load_file(Rails.root.join("db/seeds/development_log.yml"), permitted_classes: [ Date ])
    entries.map.with_index(1) { |entry, number| "#{number}. #{entry["title"]}" }
  end

  def stub_production
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
  end

  it "サンプルの会員を1人と、その会員の記事を、日記に書いた順に、1から始まる ID と番号の付いたタイトルで作る" do
    Rails.application.load_seed

    expect(Member.pluck(:firebase_uid)).to eq([ "sample-member" ])
    expect(Article.order(:id).pluck(:title)).to eq(log_titles)
    expect(Article.order(:id).ids).to eq((1..log_titles.size).to_a)
    expect(Article.distinct.pluck(:member_id)).to eq([ Member.first.id ])
  end

  it "2回実行しても、記事の件数と ID は同じになる" do
    2.times { Rails.application.load_seed }

    expect(Member.count).to eq(1)
    expect(Article.order(:id).ids).to eq((1..log_titles.size).to_a)
  end

  it "ID の順に並べた記事は、投稿日時の古い順に並ぶ" do
    Rails.application.load_seed

    created_ats = Article.order(:id).pluck(:created_at)
    expect(created_ats.each_cons(2)).to all(satisfy { |older, newer| older < newer })
  end

  it "すべての記事に、1個以上のタグを付ける" do
    Rails.application.load_seed

    expect(Article.includes(:tags).map(&:tag_names)).to all(be_present)
  end

  describe "すでにあるデータ" do
    let(:member) { Member.create!(firebase_uid: "existing-member") }
    let(:article) { member.articles.create!(title: "前からある記事", body: "本文", tag_names: [ "前からあるタグ" ]) }

    before { member.bookmarks.create!(article:) }

    it "会員、記事、タグ、ブックマークを、すべて消す" do
      Rails.application.load_seed

      expect(Member.find_by(firebase_uid: "existing-member")).to be_nil
      expect(Article.find_by(title: "前からある記事")).to be_nil
      expect(Tag.find_by(name: "前からあるタグ")).to be_nil
      expect(Bookmark.count).to eq(0)
    end

    it "途中でエラーが起きた場合、実行する前のデータが残る" do
      # 2件目の記事は本文が空なので、保存でエラーになる
      entry = { date: Date.new(2026, 10, 8), title: "1件目", tags: [ "rails" ], body: "本文" }
      allow(YAML).to receive(:safe_load_file).and_return([ entry, entry.merge(body: "") ])

      expect { Rails.application.load_seed }.to raise_error(ActiveRecord::RecordInvalid)

      expect(Article.pluck(:title)).to eq([ "前からある記事" ])
      expect(Bookmark.count).to eq(1)
    end

    describe "本番" do
      before { stub_production }

      it "ALLOW_SEED_IN_PRODUCTION がない場合、何も消さずに止まる" do
        expect { Rails.application.load_seed }
          .to raise_error(SystemExit).and output(/ALLOW_SEED_IN_PRODUCTION=1/).to_stderr

        expect(Article.pluck(:title)).to eq([ "前からある記事" ])
        expect(Bookmark.count).to eq(1)
      end

      it "ALLOW_SEED_IN_PRODUCTION=1 のとき、データを作り直す" do
        ENV["ALLOW_SEED_IN_PRODUCTION"] = "1"

        Rails.application.load_seed

        expect(Article.order(:id).pluck(:title)).to eq(log_titles)
      ensure
        ENV.delete("ALLOW_SEED_IN_PRODUCTION")
      end
    end
  end
end
