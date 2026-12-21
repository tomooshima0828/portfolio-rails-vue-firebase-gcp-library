require "rails_helper"

RSpec.describe Article, type: :model do
  let(:member) { Member.create!(firebase_uid: "uid-1") }
  let(:article) { Article.new(member:, title: "タイトル", body: "本文") }

  it "タイトル、本文、書いた会員があれば、保存できる" do
    expect(article.save).to be(true)
  end

  context "タイトルが空の場合" do
    before { article.title = "" }

    it "保存しない" do
      expect(article.save).to be(false)
      expect(article.errors).to include(:title)
    end
  end

  context "タイトルが100文字の場合" do
    before { article.title = "あ" * 100 }

    it "保存できる" do
      expect(article.save).to be(true)
    end
  end

  context "タイトルが101文字の場合" do
    before { article.title = "あ" * 101 }

    it "保存しない" do
      expect(article.save).to be(false)
      expect(article.errors).to include(:title)
    end
  end

  context "本文が空の場合" do
    before { article.body = "" }

    it "保存しない" do
      expect(article.save).to be(false)
      expect(article.errors).to include(:body)
    end
  end

  context "書いた会員がない場合" do
    before { article.member = nil }

    it "保存しない" do
      expect(article.save).to be(false)
      expect(article.errors).to include(:member)
    end
  end

  describe "会員の記事(member.articles)" do
    it "その会員が書いた記事だけを返す" do
      own = Article.create!(member:, title: "自分の記事", body: "本文")
      other = Member.create!(firebase_uid: "uid-2")
      Article.create!(member: other, title: "別の会員の記事", body: "本文")

      expect(member.articles).to contain_exactly(own)
    end
  end

  describe "タグ(tag_names)" do
    it "入れた名前のタグを付ける。ないタグは作り、すでにあるタグは作らずに使う" do
      Tag.create!(name: "rails")
      article.tag_names = [ "rails", "vue" ]

      expect { article.save! }.to change(Tag, :count).by(1)
      expect(article.reload.tag_names).to eq([ "rails", "vue" ])
    end

    it "空の名前と重複を除き、小文字にそろえたタグを付ける" do
      article.tag_names = [ "Rails", " rails ", "", "Vue" ]
      article.save!

      expect(article.reload.tag_names).to eq([ "rails", "vue" ])
    end

    it "入れ直した名前に付け替える。外したタグの行は残る" do
      article.tag_names = [ "rails", "vue" ]
      article.save!

      article.tag_names = [ "vue", "peach" ]
      article.save!

      expect(article.reload.tag_names).to eq([ "peach", "vue" ])
      expect(Tag.exists?(name: "rails")).to be(true)
    end

    context "6個の名前を入れた場合" do
      before { article.tag_names = %w[a b c d e f] }

      it "保存しない。タグの行も作らない" do
        expect { article.save }.not_to change(Tag, :count)
        expect(article.errors).to include(:tag_names)
        expect(article).not_to be_persisted
      end
    end

    context "重複を除くと5個になる名前を入れた場合" do
      before { article.tag_names = %w[a b c d e A] }

      it "保存できる" do
        expect(article.save).to be(true)
      end
    end

    context "20文字の名前を入れた場合" do
      before { article.tag_names = [ "あ" * 20 ] }

      it "保存できる" do
        expect(article.save).to be(true)
      end
    end

    context "21文字の名前を入れた場合" do
      before { article.tag_names = [ "あ" * 21 ] }

      it "保存しない" do
        expect(article.save).to be(false)
        expect(article.errors).to include(:tag_names)
      end
    end

    it "tag_names を入れずに保存した場合(タイトルだけの更新など)、今のタグを変えない" do
      article.tag_names = [ "rails" ]
      article.save!

      saved = Article.find(article.id)
      saved.update!(title: "新しいタイトル")

      expect(saved.reload.tag_names).to eq([ "rails" ])
    end

    it "タグの名前を、名前の順(文字コードの順)に並べて返す" do
      article.tag_names = [ "vue", "テスト", "rails" ]
      article.save!

      expect(article.reload.tag_names).to eq([ "rails", "vue", "テスト" ])
    end

    it "記事を削除したとき、つながり(article_tags)の行を消し、タグ(tags)の行は残す" do
      article.tag_names = [ "rails", "vue" ]
      article.save!

      article.destroy!

      expect(ArticleTag.count).to eq(0)
      expect(Tag.count).to eq(2)
    end
  end

  describe "ブックマーク" do
    it "記事を削除したとき、その記事のブックマークを消し、ほかの記事のブックマークは残す" do
      article.save!
      other_article = Article.create!(member:, title: "ほかの記事", body: "本文")
      other_member = Member.create!(firebase_uid: "uid-2")
      Bookmark.create!(member:, article:)
      Bookmark.create!(member: other_member, article:)
      other_bookmark = Bookmark.create!(member:, article: other_article)

      article.destroy!

      expect(Bookmark.all).to contain_exactly(other_bookmark)
    end
  end
end
