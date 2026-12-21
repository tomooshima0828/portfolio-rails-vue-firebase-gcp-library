require "rails_helper"

RSpec.describe "ブックマークの API", type: :request do
  before { stub_firebase_public_keys }

  # ログインする会員。ID トークンの uid が、この会員の firebase_uid と同じなので、API はこの会員を特定する
  let(:member) { Member.create!(firebase_uid: "uid-1") }
  let(:other_member) { Member.create!(firebase_uid: "uid-2") }
  let(:author) { Member.create!(firebase_uid: "uid-author") }
  let(:article) { Article.create!(member: author, title: "タイトル", body: "本文") }
  let(:headers) { auth_header(firebase_id_token(uid: "uid-1")) }
  let(:path) { "/api/articles/#{article.id}/bookmark" }

  # 一覧の API が返す記事と同じ形の Hash にする(articles_spec.rb と同じ)
  def article_summary_json(article)
    {
      "id" => article.id,
      "title" => article.title,
      "excerpt" => article.body,
      "member_id" => article.member_id,
      "created_at" => article.created_at.as_json,
      "updated_at" => article.updated_at.as_json,
      "tag_names" => article.tag_names,
      "bookmarks_count" => article.bookmarks_count
    }
  end

  # 記事の ID がないときの振る舞い。send_request は、describe ごとに、確かめる HTTP メソッドで定義する
  shared_examples :article_not_found do
    let(:path) { "/api/articles/0/bookmark" }

    it "404 と、not_found を返し、ブックマークを変えない" do
      expect { send_request }.not_to change(Bookmark, :count)
      expect(response).to have_http_status(:not_found)
      expect(response.parsed_body).to eq("error" => "not_found")
    end
  end

  shared_examples :authentication_failure do
    it "401 を返し、ブックマークを変えない" do
      expect { send_request }.not_to change(Bookmark, :count)
      expect(response).to have_http_status(:unauthorized)
    end
  end

  # ID トークンがない場合と、無効な場合
  shared_examples :authentication_failures do
    context "Authorization header がない場合" do
      let(:headers) { {} }

      it_behaves_like :authentication_failure
    end

    context "別の鍵で署名されている場合" do
      let(:headers) { auth_header(firebase_id_token(uid: "uid-1", key: OpenSSL::PKey::RSA.generate(2048))) }

      it_behaves_like :authentication_failure
    end
  end

  describe "POST /api/articles/:id/bookmark" do
    subject(:send_request) { post path, headers: }

    context "ブックマークしていない記事の場合" do
      # ほかの会員のブックマークを1つ置き、返す数が「1」ではなく、記事の数(2)であることを確かめる
      before { Bookmark.create!(member: other_member, article:) }

      it "その会員のブックマークを作り、201 と、記事の新しい bookmarks_count を返す" do
        expect { send_request }.to change { member.bookmarks.count }.by(1)
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to eq("bookmarks_count" => 2)
      end
    end

    context "すでにブックマークした記事の場合" do
      before { Bookmark.create!(member:, article:) }

      it "ブックマークを増やさず、200 と、今の bookmarks_count を返す" do
        expect { send_request }.not_to change(Bookmark, :count)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq("bookmarks_count" => 1)
      end
    end

    context "指定した ID の記事がない場合" do
      it_behaves_like :article_not_found
    end

    it_behaves_like :authentication_failures
  end

  describe "DELETE /api/articles/:id/bookmark" do
    subject(:send_request) { delete path, headers: }

    # ほかの会員のブックマークは、消さずに残すことを確かめる
    let!(:other_bookmark) { Bookmark.create!(member: other_member, article:) }

    context "ブックマークした記事の場合" do
      before { Bookmark.create!(member:, article:) }

      it "その会員のブックマークだけを消し、200 と、記事の新しい bookmarks_count を返す" do
        expect { send_request }.to change { member.bookmarks.count }.by(-1)
        expect(Bookmark.exists?(other_bookmark.id)).to be(true)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq("bookmarks_count" => 1)
      end
    end

    context "ブックマークしていない記事の場合" do
      it "何も消さず、200 と、今の bookmarks_count を返す" do
        expect { send_request }.not_to change(Bookmark, :count)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq("bookmarks_count" => 1)
      end
    end

    context "指定した ID の記事がない場合" do
      it_behaves_like :article_not_found
    end

    # ログインしていないリクエストで、ログインする会員のブックマークが消えないことを確かめる
    context "その会員のブックマークがあるとき" do
      before { Bookmark.create!(member:, article:) }

      it_behaves_like :authentication_failures
    end
  end

  describe "GET /api/articles/:id/bookmark" do
    subject(:send_request) { get path, headers: }

    context "ブックマークした記事の場合" do
      before { Bookmark.create!(member:, article:) }

      it "204 と、空の body を返す" do
        send_request

        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_empty
      end
    end

    context "ブックマークしていない記事の場合" do
      # ほかの会員がブックマークしていても、その会員のブックマークとは扱わない
      before { Bookmark.create!(member: other_member, article:) }

      it "404 と、not_found を返す" do
        send_request

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "not_found")
      end
    end

    context "指定した ID の記事がない場合" do
      it_behaves_like :article_not_found
    end

    it_behaves_like :authentication_failures
  end

  describe "GET /api/bookmarks" do
    subject(:send_request) { get "/api/bookmarks", params:, headers: }

    let(:params) { {} }

    # 記事を count 件作り、会員がブックマークする。ブックマークの日時を1時間ずつずらすので、返す配列はブックマークした新しい順に並ぶ
    def bookmark_articles(count)
      Array.new(count) do |i|
        article = Article.create!(member: author, title: "記事 #{i + 1}", body: "本文")
        Bookmark.create!(member:, article:, created_at: (i + 1).hours.ago)
        article
      end
    end

    context "複数の会員がブックマークしている場合" do
      it "その会員がブックマークした記事だけを、ブックマークした新しい順に返す" do
        # 記事の作成の順と、ブックマークの順をずらし、ブックマークの日時で並べていることを確かめる
        first = Article.create!(member: author, title: "先に作った記事", body: "本文")
        second = Article.create!(member: author, title: "後に作った記事", body: "本文")
        not_bookmarked = Article.create!(member: author, title: "ほかの会員だけの記事", body: "本文")
        Bookmark.create!(member:, article: second, created_at: 2.hours.ago)
        Bookmark.create!(member:, article: first, created_at: 1.hour.ago)
        Bookmark.create!(member: other_member, article: not_bookmarked)
        Bookmark.create!(member: other_member, article: first)

        send_request

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["articles"]).to eq([ article_summary_json(first.reload), article_summary_json(second.reload) ])
      end

      it "ブックマークした日時が同じ記事は、ブックマークの id の大きい順に返す" do
        created_at = 1.hour.ago
        first = Article.create!(member: author, title: "先", body: "本文")
        second = Article.create!(member: author, title: "後", body: "本文")
        Bookmark.create!(member:, article: first, created_at:)
        Bookmark.create!(member:, article: second, created_at:)

        send_request

        expect(response.parsed_body["articles"].pluck("id")).to eq([ second.id, first.id ])
      end
    end

    # 1ページ目が20件で埋まり、2ページ目に1件残る、最小の件数
    context "ブックマークが21件ある場合" do
      let!(:articles) { bookmark_articles(21) }
      let(:first_page_ids) { articles.first(20).map(&:id) }

      context "page が 2 の場合" do
        let(:params) { { page: 2 } }

        it "残りの1件と、ページの情報を返す" do
          send_request

          expect(response.parsed_body["articles"].pluck("id")).to eq([ articles.last.id ])
          expect(response.parsed_body["meta"]).to eq("page" => 2, "per_page" => 20, "total_count" => 21, "total_pages" => 2)
        end
      end

      it "page を指定しない場合、1ページ目の20件を返す" do
        send_request

        expect(response.parsed_body["articles"].pluck("id")).to eq(first_page_ids)
        expect(response.parsed_body["meta"]["page"]).to eq(1)
      end

      context "page が1以上の整数でない場合" do
        let(:params) { { page: "abc" } }

        it "1ページ目を返す" do
          send_request

          expect(response.parsed_body["articles"].pluck("id")).to eq(first_page_ids)
          expect(response.parsed_body["meta"]["page"]).to eq(1)
        end
      end

      context "page が最後のページより後の場合" do
        let(:params) { { page: 3 } }

        it "200 と、空の articles と、ページの情報を返す" do
          send_request

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body).to eq(
            "articles" => [],
            "meta" => { "page" => 3, "per_page" => 20, "total_count" => 21, "total_pages" => 2 }
          )
        end
      end
    end

    context "ブックマークが1件もない場合" do
      # ほかの会員のブックマークは数えないことを確かめる
      before { Bookmark.create!(member: other_member, article:) }

      it "200 と、空の articles と、件数が0のページの情報を返す" do
        send_request

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "articles" => [],
          "meta" => { "page" => 1, "per_page" => 20, "total_count" => 0, "total_pages" => 0 }
        )
      end
    end

    it_behaves_like :authentication_failures
  end
end
