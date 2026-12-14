require "rails_helper"

RSpec.describe "記事の API", type: :request do
  # API が返す記事と同じ形の Hash にする
  def article_json(article)
    {
      "id" => article.id,
      "title" => article.title,
      "body" => article.body,
      "member_id" => article.member_id,
      "created_at" => article.created_at.as_json,
      "updated_at" => article.updated_at.as_json
    }
  end

  # 一覧の API が返す記事と同じ形の Hash にする。一覧は、本文(body)の代わりに抜粋(excerpt)を返す
  def article_summary_json(article, excerpt: article.body)
    {
      "id" => article.id,
      "title" => article.title,
      "excerpt" => excerpt,
      "member_id" => article.member_id,
      "created_at" => article.created_at.as_json,
      "updated_at" => article.updated_at.as_json
    }
  end

  describe "POST /api/articles" do
    before { stub_firebase_public_keys }

    let(:headers) { auth_header(firebase_id_token(uid: "uid-1")) }
    let(:params) { { article: { title: "タイトル", body: "本文" } } }

    context "ログイン済みの会員が、タイトルと本文を送った場合" do
      it "その会員の記事として保存し、201 と保存した記事を返す" do
        expect {
          post "/api/articles", params:, headers:, as: :json
        }.to change(Article, :count).by(1)

        article = Article.last
        expect(article).to have_attributes(title: "タイトル", body: "本文")
        expect(article.member.firebase_uid).to eq("uid-1")
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to eq(article_json(article))
      end
    end

    context "リクエストに、別の会員の member_id が含まれている場合" do
      let(:other_member) { Member.create!(firebase_uid: "uid-2") }
      let(:params) { { article: { title: "タイトル", body: "本文", member_id: other_member.id } } }

      it "それを使わず、ログインしている会員の記事として保存する" do
        post "/api/articles", params:, headers:, as: :json

        expect(response).to have_http_status(:created)
        expect(Article.last.member.firebase_uid).to eq("uid-1")
      end
    end

    shared_examples :validation_failure do |field|
      it "422 と、#{field} のエラーを返し、記事を保存しない" do
        expect {
          post "/api/articles", params:, headers:, as: :json
        }.not_to change(Article, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"].keys).to eq([ field ])
      end
    end

    context "タイトルが空の場合" do
      let(:params) { { article: { title: "", body: "本文" } } }

      it_behaves_like :validation_failure, "title"
    end

    context "タイトルが101文字の場合" do
      let(:params) { { article: { title: "あ" * 101, body: "本文" } } }

      it_behaves_like :validation_failure, "title"
    end

    context "本文が空の場合" do
      let(:params) { { article: { title: "タイトル", body: "" } } }

      it_behaves_like :validation_failure, "body"
    end

    context "記事の項目が1つもない場合" do
      let(:params) { {} }

      it "400 を返し、記事を保存しない" do
        expect {
          post "/api/articles", params:, headers:, as: :json
        }.not_to change(Article, :count)
        expect(response).to have_http_status(:bad_request)
      end
    end

    shared_examples :authentication_failure do
      it "401 を返し、記事を保存しない" do
        expect {
          post "/api/articles", params:, headers:, as: :json
        }.not_to change(Article, :count)
        expect(response).to have_http_status(:unauthorized)
      end
    end

    context "Authorization ヘッダーがない場合" do
      let(:headers) { {} }

      it_behaves_like :authentication_failure
    end

    context "別の鍵で署名されている場合" do
      let(:headers) { auth_header(firebase_id_token(key: OpenSSL::PKey::RSA.generate(2048))) }

      it_behaves_like :authentication_failure
    end
  end

  describe "GET /api/articles" do
    let(:member) { Member.create!(firebase_uid: "uid-1") }

    # 記事を count 件作る。作成日時を1時間ずつずらすので、返す配列は新しい順に並ぶ
    def create_articles(count)
      Array.new(count) do |i|
        Article.create!(member:, title: "#{i + 1}時間前", body: "本文", created_at: (i + 1).hours.ago)
      end
    end

    context "複数の会員の記事がある場合" do
      it "すべての会員の記事を、新しい順に返す" do
        other_member = Member.create!(firebase_uid: "uid-2")
        # id の順と作成日時の順をずらし、作成日時で並べていることを確かめる
        oldest = Article.create!(member:, title: "2日前", body: "本文", created_at: 2.days.ago)
        newest = Article.create!(member: other_member, title: "1時間前", body: "本文", created_at: 1.hour.ago)
        middle = Article.create!(member:, title: "1日前", body: "本文", created_at: 1.day.ago)

        get "/api/articles"

        expect(response.parsed_body["articles"]).to eq([ article_summary_json(newest), article_summary_json(middle), article_summary_json(oldest) ])
      end

      it "作成日時が同じ記事は、id の大きい順に返す" do
        created_at = 1.hour.ago
        first = Article.create!(member:, title: "先", body: "本文", created_at:)
        second = Article.create!(member:, title: "後", body: "本文", created_at:)

        get "/api/articles"

        expect(response.parsed_body["articles"].pluck("id")).to eq([ second.id, first.id ])
      end
    end

    # 1ページ目が20件で埋まり、2ページ目に1件残る、最小の件数
    context "記事が21件ある場合" do
      let!(:articles) { create_articles(21) }
      let(:first_page_ids) { articles.first(20).map(&:id) }

      it "1ページ目に、新しい順の20件を返す" do
        get "/api/articles", params: { page: 1 }

        expect(response.parsed_body["articles"].pluck("id")).to eq(first_page_ids)
      end

      it "2ページ目に、残りの1件を返す" do
        get "/api/articles", params: { page: 2 }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ articles.last.id ])
      end

      it "記事と一緒に、ページの情報を返す" do
        get "/api/articles", params: { page: 2 }

        expect(response.parsed_body["meta"]).to eq("page" => 2, "per_page" => 20, "total_count" => 21, "total_pages" => 2)
      end

      it "page を指定しない場合、1ページ目を返す" do
        get "/api/articles"

        expect(response.parsed_body["articles"].pluck("id")).to eq(first_page_ids)
        expect(response.parsed_body["meta"]["page"]).to eq(1)
      end

      # 2.5 と 2abc は、to_i で読むと 2 になる。2ページ目ではなく1ページ目を返すことで、to_i を使っていないことも確かめる
      [ "0", "-1", "abc", "2.5", "2abc" ].each do |page|
        it "page が #{page} の場合、1ページ目を返す" do
          get "/api/articles", params: { page: }

          expect(response.parsed_body["articles"].pluck("id")).to eq(first_page_ids)
          expect(response.parsed_body["meta"]["page"]).to eq(1)
        end
      end

      it "page が最後のページより後の場合、200 と、空の articles と、ページの情報を返す" do
        get "/api/articles", params: { page: 3 }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "articles" => [],
          "meta" => { "page" => 3, "per_page" => 20, "total_count" => 21, "total_pages" => 2 }
        )
      end

      # OFFSET の値が、データベースの整数(bigint)で扱える上限を超える大きさ
      it "page が非常に大きい数の場合も、200 と空の articles を返す" do
        get "/api/articles", params: { page: 10**20 }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["articles"]).to eq([])
      end
    end

    # 文字数は、日本語でも1文字を1と数える。100文字と101文字の境目で確かめる
    context "本文が100文字の場合" do
      it "抜粋は本文のままにする" do
        article = Article.create!(member:, title: "100文字", body: "あ" * 100)

        get "/api/articles"

        expect(response.parsed_body["articles"]).to eq([ article_summary_json(article) ])
      end
    end

    context "本文が101文字の場合" do
      it "抜粋は、先頭の100文字の後に「…」を付ける" do
        article = Article.create!(member:, title: "101文字", body: "あ" * 100 + "い")

        get "/api/articles"

        expect(response.parsed_body["articles"]).to eq([ article_summary_json(article, excerpt: "あ" * 100 + "…") ])
      end
    end

    it "ログインしていなくても、200 を返す" do
      get "/api/articles"

      expect(response).to have_http_status(:ok)
    end

    context "記事が1件もない場合" do
      it "空の articles と、件数が0のページの情報を返す" do
        get "/api/articles"

        expect(response.parsed_body).to eq(
          "articles" => [],
          "meta" => { "page" => 1, "per_page" => 20, "total_count" => 0, "total_pages" => 0 }
        )
      end
    end
  end

  describe "GET /api/articles/:id" do
    let(:member) { Member.create!(firebase_uid: "uid-1") }
    let(:article) { Article.create!(member:, title: "タイトル", body: "本文") }

    context "指定した ID の記事がある場合" do
      it "200 と、その記事を返す" do
        get "/api/articles/#{article.id}"

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(article_json(article))
      end
    end

    it "ログインしていなくても、200 を返す" do
      get "/api/articles/#{article.id}"

      expect(response).to have_http_status(:ok)
    end

    # テストの環境では、何もしなくても Rails が 404 を返す。自分で返していることを、本文の形で確かめる
    shared_examples :not_found do
      it "404 と、not_found を返す" do
        get path

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "not_found")
      end
    end

    context "指定した ID の記事がない場合" do
      let(:path) { "/api/articles/0" }

      it_behaves_like :not_found
    end

    context "ID が数字でない場合" do
      let(:path) { "/api/articles/abc" }

      it_behaves_like :not_found
    end
  end

  describe "PATCH /api/articles/:id" do
    before { stub_firebase_public_keys }

    let(:member) { Member.create!(firebase_uid: "uid-1") }
    let!(:article) { Article.create!(member:, title: "前のタイトル", body: "前の本文") }
    let(:headers) { auth_header(firebase_id_token(uid: "uid-1")) }
    let(:path) { "/api/articles/#{article.id}" }
    let(:params) { { article: { title: "新しいタイトル", body: "新しい本文" } } }

    # 失敗したときに、DB の記事が前のままであることを確かめる
    shared_examples :not_updated do
      it "記事を更新しない" do
        patch path, params:, headers:, as: :json

        expect(article.reload).to have_attributes(title: "前のタイトル", body: "前の本文")
      end
    end

    context "ログイン済みの会員が、自分の記事に正しい値を送った場合" do
      it "記事を更新し、200 と更新後の記事を返す" do
        patch path, params:, headers:, as: :json

        expect(article.reload).to have_attributes(title: "新しいタイトル", body: "新しい本文")
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(article_json(article))
      end
    end

    context "タイトルが空の場合" do
      let(:params) { { article: { title: "", body: "新しい本文" } } }

      it "422 と、title のエラーを返す" do
        patch path, params:, headers:, as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body["errors"].keys).to eq([ "title" ])
      end

      it_behaves_like :not_updated
    end

    context "他人の記事の場合" do
      let(:headers) { auth_header(firebase_id_token(uid: "uid-2")) }

      it "404 と、not_found を返す" do
        patch path, params:, headers:, as: :json

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "not_found")
      end

      it_behaves_like :not_updated
    end

    context "指定した ID の記事がない場合" do
      let(:path) { "/api/articles/0" }

      it "404 と、not_found を返す" do
        patch path, params:, headers:, as: :json

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "not_found")
      end
    end

    shared_examples :authentication_failure do
      it "401 を返す" do
        patch path, params:, headers:, as: :json

        expect(response).to have_http_status(:unauthorized)
      end

      it_behaves_like :not_updated
    end

    context "Authorization ヘッダーがない場合" do
      let(:headers) { {} }

      it_behaves_like :authentication_failure
    end

    context "別の鍵で署名されている場合" do
      let(:headers) { auth_header(firebase_id_token(uid: "uid-1", key: OpenSSL::PKey::RSA.generate(2048))) }

      it_behaves_like :authentication_failure
    end
  end

  describe "DELETE /api/articles/:id" do
    before { stub_firebase_public_keys }

    let(:member) { Member.create!(firebase_uid: "uid-1") }
    let!(:article) { Article.create!(member:, title: "タイトル", body: "本文") }
    let(:headers) { auth_header(firebase_id_token(uid: "uid-1")) }
    let(:path) { "/api/articles/#{article.id}" }

    # 失敗したときに、DB に記事が残っていることを確かめる
    shared_examples :not_deleted do
      it "記事を削除しない" do
        expect {
          delete(path, headers:)
        }.not_to change(Article, :count)
        expect(Article.exists?(article.id)).to be(true)
      end
    end

    context "ログイン済みの会員が、自分の記事を指定した場合" do
      it "記事を削除し、本文なしの 204 を返す" do
        expect {
          delete(path, headers:)
        }.to change(Article, :count).by(-1)
        expect(Article.exists?(article.id)).to be(false)
        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_empty
      end
    end

    context "他人の記事の場合" do
      let(:headers) { auth_header(firebase_id_token(uid: "uid-2")) }

      it "404 と、not_found を返す" do
        delete(path, headers:)

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "not_found")
      end

      it_behaves_like :not_deleted
    end

    context "指定した ID の記事がない場合" do
      let(:path) { "/api/articles/0" }

      it "404 と、not_found を返す" do
        delete(path, headers:)

        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("error" => "not_found")
      end
    end

    shared_examples :authentication_failure do
      it "401 を返す" do
        delete(path, headers:)

        expect(response).to have_http_status(:unauthorized)
      end

      it_behaves_like :not_deleted
    end

    context "Authorization ヘッダーがない場合" do
      let(:headers) { {} }

      it_behaves_like :authentication_failure
    end

    context "別の鍵で署名されている場合" do
      let(:headers) { auth_header(firebase_id_token(uid: "uid-1", key: OpenSSL::PKey::RSA.generate(2048))) }

      it_behaves_like :authentication_failure
    end
  end
end
