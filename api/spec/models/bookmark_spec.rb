require "rails_helper"

RSpec.describe Bookmark, type: :model do
  let(:member) { Member.create!(firebase_uid: "uid-1") }
  let(:article) { Article.create!(member:, title: "タイトル", body: "本文") }

  it "会員と記事があれば、保存できる" do
    expect(Bookmark.new(member:, article:).save).to be(true)
  end

  describe "記事のブックマークの数(bookmarks_count)" do
    it "ブックマークを作ると1増え、消すと1減る" do
      bookmark = Bookmark.create!(member:, article:)
      expect(article.reload.bookmarks_count).to eq(1)

      bookmark.destroy!
      expect(article.reload.bookmarks_count).to eq(0)
    end
  end

  context "同じ会員と同じ記事のブックマークがすでにある場合" do
    before { Bookmark.create!(member:, article:) }

    it "DB が2つ目を保存せず、ブックマークの数も変わらない" do
      expect { Bookmark.create!(member:, article:) }.to raise_error(ActiveRecord::RecordNotUnique)
      expect(Bookmark.count).to eq(1)
      expect(article.reload.bookmarks_count).to eq(1)
    end
  end
end
