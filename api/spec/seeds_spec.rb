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

  describe "タグ" do
    # サンプルの記事ごとの、タグの名前の並び
    def sample_tag_names
      sample_member.articles.includes(:tags).order(:id).map(&:tag_names)
    end

    it "サンプルの記事のすべてに、1個以上のタグを付ける" do
      Rails.application.load_seed

      expect(sample_tag_names).to all(be_present)
    end

    # 本番には、タグのないサンプルの記事が、Issue #56 の seed ですでに入っている
    it "タグのないサンプルの記事がある DB で実行したとき、その記事にタグを付ける" do
      Rails.application.load_seed
      ArticleTag.delete_all

      Rails.application.load_seed

      expect(sample_tag_names).to all(be_present)
    end

    it "2回実行しても、記事のタグは同じままで、タグとつながりの行は増えない" do
      Rails.application.load_seed
      tag_names = sample_tag_names
      tag_count = Tag.count
      article_tag_count = ArticleTag.count

      Rails.application.load_seed

      expect(sample_tag_names).to eq(tag_names)
      expect(Tag.count).to eq(tag_count)
      expect(ArticleTag.count).to eq(article_tag_count)
    end

    # 一覧は 20件ずつなので、タグで絞り込んだまま「次へ」で2ページ目に移ることを、画面で確かめられるようにする
    it "20件を超える記事に付いたタグがある" do
      Rails.application.load_seed

      expect(ArticleTag.group(:tag_id).count.values.max).to be > 20
    end
  end
end
