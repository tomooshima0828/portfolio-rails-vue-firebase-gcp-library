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
      "updated_at" => article.updated_at.as_json,
      "tag_names" => article.tag_names,
      "bookmarks_count" => article.bookmarks_count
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
      "updated_at" => article.updated_at.as_json,
      "tag_names" => article.tag_names,
      "bookmarks_count" => article.bookmarks_count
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

    context "タグの名前を送った場合" do
      let(:params) { { article: { title: "タイトル", body: "本文", tag_names: [ "Rails", "vue" ] } } }

      it "タグを付けて保存し、201 と、tag_names を含む記事を返す" do
        post "/api/articles", params:, headers:, as: :json

        article = Article.last
        expect(article.tag_names).to eq([ "rails", "vue" ])
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to eq(article_json(article))
      end
    end

    context "タグの名前が6個の場合" do
      let(:params) { { article: { title: "タイトル", body: "本文", tag_names: %w[a b c d e f] } } }

      it_behaves_like :validation_failure, "tag_names"

      it "エラーの文は、5個までであることを示す" do
        post "/api/articles", params:, headers:, as: :json

        expect(response.parsed_body["errors"]["tag_names"]).to eq([ "must be 5 or fewer" ])
      end
    end

    context "タグの名前に21文字のものがある場合" do
      let(:params) { { article: { title: "タイトル", body: "本文", tag_names: [ "あ" * 21 ] } } }

      it_behaves_like :validation_failure, "tag_names"

      it "エラーの文は、20文字までであることを示す" do
        post "/api/articles", params:, headers:, as: :json

        expect(response.parsed_body["errors"]["tag_names"]).to eq([ "must each be 20 characters or fewer" ])
      end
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

    context "Authorization header がない場合" do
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

    context "タグの付いた記事がある場合" do
      it "記事ごとに、tag_names を返す" do
        article = Article.create!(member:, title: "タグあり", body: "本文", tag_names: [ "vue", "rails" ])

        get "/api/articles"

        expect(response.parsed_body["articles"]).to eq([ article_summary_json(article) ])
        expect(response.parsed_body["articles"].first["tag_names"]).to eq([ "rails", "vue" ])
      end
    end

    context "ブックマークされた記事がある場合" do
      it "記事ごとに、ブックマークの数(bookmarks_count)を返す" do
        article = Article.create!(member:, title: "ブックマークあり", body: "本文")
        Bookmark.create!(member:, article:)
        Bookmark.create!(member: Member.create!(firebase_uid: "uid-2"), article:)

        get "/api/articles"

        expect(response.parsed_body["articles"].first["bookmarks_count"]).to eq(2)
      end
    end

    describe "タグでの絞り込み(tag)" do
      let!(:rails_old) { Article.create!(member:, title: "rails 古い", body: "本文", created_at: 2.hours.ago, tag_names: [ "rails" ]) }
      let!(:vue_only) { Article.create!(member:, title: "vue だけ", body: "本文", created_at: 90.minutes.ago, tag_names: [ "vue" ]) }
      let!(:rails_new) { Article.create!(member:, title: "rails 新しい", body: "本文", created_at: 1.hour.ago, tag_names: [ "rails", "vue" ]) }

      it "そのタグが付いた記事だけを、新しい順に返し、件数も絞った記事で数える" do
        get "/api/articles", params: { tag: "rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ rails_new.id, rails_old.id ])
        expect(response.parsed_body["meta"]).to eq("page" => 1, "per_page" => 20, "total_count" => 2, "total_pages" => 1)
      end

      it "絞り込んだ記事の tag_names は、絞ったタグだけでなく、その記事のタグをすべて含む" do
        get "/api/articles", params: { tag: "rails" }

        expect(response.parsed_body["articles"].first["tag_names"]).to eq([ "rails", "vue" ])
      end

      it "tag の前後の空白を取り、小文字にそろえてから探す" do
        get "/api/articles", params: { tag: " Rails " }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ rails_new.id, rails_old.id ])
      end

      it "tag が空の場合、絞り込まずに返す" do
        get "/api/articles", params: { tag: "" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ rails_new.id, vue_only.id, rails_old.id ])
      end

      shared_examples :no_tagged_articles do
        it "200 と、空の articles と、件数が0のページの情報を返す" do
          get "/api/articles", params: { tag: }

          expect(response).to have_http_status(:ok)
          expect(response.parsed_body).to eq(
            "articles" => [],
            "meta" => { "page" => 1, "per_page" => 20, "total_count" => 0, "total_pages" => 0 }
          )
        end
      end

      context "その名前のタグがない場合" do
        let(:tag) { "peach" }

        it_behaves_like :no_tagged_articles
      end

      # 記事から外されたタグの行は、tags に残る
      context "タグはあるが、付いた記事がない場合" do
        let(:tag) { "peach" }

        before { Tag.create!(name: "peach") }

        it_behaves_like :no_tagged_articles
      end
    end

    context "タグの付いた記事が21件ある場合" do
      it "タグで絞り込んだまま、ページに分けて返す" do
        tagged = create_articles(21).each { |article| article.update!(tag_names: [ "rails" ]) }
        Article.create!(member:, title: "タグなし", body: "本文")

        get "/api/articles", params: { page: 2, tag: "rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ tagged.last.id ])
        expect(response.parsed_body["meta"]).to eq("page" => 2, "per_page" => 20, "total_count" => 21, "total_pages" => 2)
      end
    end

    describe "キーワードでの絞り込み(q)" do
      let!(:title_match) { Article.create!(member:, title: "Rails のトランザクション", body: "本文", created_at: 3.hours.ago, tag_names: [ "rails" ]) }
      let!(:body_match) { Article.create!(member:, title: "Vue の画面", body: "Rails の API を呼ぶ", created_at: 2.hours.ago, tag_names: [ "vue" ]) }
      let!(:unrelated) { Article.create!(member:, title: "Docker の設定", body: "compose を使う", created_at: 1.hour.ago) }

      it "タイトルか本文に q を含む記事だけを、新しい順に返し、件数も絞った記事で数える" do
        get "/api/articles", params: { q: "Rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ body_match.id, title_match.id ])
        expect(response.parsed_body["meta"]).to eq("page" => 1, "per_page" => 20, "total_count" => 2, "total_pages" => 1)
      end

      it "英字の大文字と小文字を区別せずに探す" do
        get "/api/articles", params: { q: "rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ body_match.id, title_match.id ])
      end

      # Vue はタイトル、Rails は本文にある。「Rails」だけを含む title_match は返さない
      it "半角の空白で区切った複数の語は、すべての語を含む記事だけを返す" do
        get "/api/articles", params: { q: "Vue Rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ body_match.id ])
      end

      it "全角の空白も、語の区切りとして扱う" do
        get "/api/articles", params: { q: "Vue　Rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ body_match.id ])
      end

      # タグ vue だけなら2件、q の Rails だけなら2件が合う。両方に合うのは body_match だけ
      it "tag と q の両方を指定した場合、両方を満たす記事だけを返す" do
        Article.create!(member:, title: "Vue のテスト", body: "本文", tag_names: [ "vue" ])

        get "/api/articles", params: { tag: "vue", q: "Rails" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ body_match.id ])
      end

      it "q を含む記事がない場合、200 と、空の articles と、件数が0のページの情報を返す" do
        get "/api/articles", params: { q: "Python" }

        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "articles" => [],
          "meta" => { "page" => 1, "per_page" => 20, "total_count" => 0, "total_pages" => 0 }
        )
      end

      [ "", "　 " ].each do |q|
        it "q が #{q.inspect} の場合、絞り込まずに返す" do
          get "/api/articles", params: { q: }

          expect(response.parsed_body["articles"].pluck("id")).to eq([ unrelated.id, body_match.id, title_match.id ])
        end
      end

      # ILIKE では、% は「何文字でも」、_ は「どれか1文字」、\ は次の文字をそのまま扱う印になる。
      # q のこれらの文字は、文字そのものとして探す
      {
        "100%" => [ "100% の確認", "1000 件" ],
        "a_b" => [ "a_b の書き方", "axb の書き方" ],
        "C:\\temp" => [ "C:\\temp に置く", "C:temp に置く" ]
      }.each do |q, (matching_body, other_body)|
        it "q が #{q} の場合、#{q} を文字そのものとして探す" do
          matching = Article.create!(member:, title: "記号", body: matching_body)
          Article.create!(member:, title: "記号", body: other_body)

          get "/api/articles", params: { q: }

          expect(response.parsed_body["articles"].pluck("id")).to eq([ matching.id ])
        end
      end
    end

    context "q を含む記事が21件ある場合" do
      it "キーワードで絞り込んだまま、ページに分けて返す" do
        matched = create_articles(21)
        Article.create!(member:, title: "合わない記事", body: "本文")

        get "/api/articles", params: { page: 2, q: "時間前" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ matched.last.id ])
        expect(response.parsed_body["meta"]).to eq("page" => 2, "per_page" => 20, "total_count" => 21, "total_pages" => 2)
      end
    end

    describe "並び順(sort)" do
      it "sort が asc の場合、記事を古い順に返す" do
        # id の順と作成日時の順をずらし、作成日時で並べていることを確かめる
        newest = Article.create!(member:, title: "1時間前", body: "本文", created_at: 1.hour.ago)
        oldest = Article.create!(member:, title: "2日前", body: "本文", created_at: 2.days.ago)
        middle = Article.create!(member:, title: "1日前", body: "本文", created_at: 1.day.ago)

        get "/api/articles", params: { sort: "asc" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ oldest.id, middle.id, newest.id ])
      end

      it "sort が asc で、作成日時が同じ記事は、id の小さい順に返す" do
        created_at = 1.hour.ago
        first = Article.create!(member:, title: "先", body: "本文", created_at:)
        second = Article.create!(member:, title: "後", body: "本文", created_at:)

        get "/api/articles", params: { sort: "asc" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ first.id, second.id ])
      end

      # 古い順の2ページ目に残るのは、最も新しい記事
      it "記事が21件あり、sort が asc の場合、2ページ目に最も新しい1件を返す" do
        articles = create_articles(21)

        get "/api/articles", params: { page: 2, sort: "asc" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ articles.first.id ])
      end

      it "tag と q と sort を指定した場合、両方を満たす記事だけを、古い順に返す" do
        both_new = Article.create!(member:, title: "Rails の新しい記事", body: "本文", created_at: 1.hour.ago, tag_names: [ "rails" ])
        both_old = Article.create!(member:, title: "Rails の古い記事", body: "本文", created_at: 2.hours.ago, tag_names: [ "rails" ])
        Article.create!(member:, title: "Rails のタグなし", body: "本文", created_at: 3.hours.ago)
        Article.create!(member:, title: "語なし", body: "本文", created_at: 4.hours.ago, tag_names: [ "rails" ])

        get "/api/articles", params: { tag: "rails", q: "Rails", sort: "asc" }

        expect(response.parsed_body["articles"].pluck("id")).to eq([ both_old.id, both_new.id ])
      end

      [ "", "desc", "abc", [ "asc" ] ].each do |sort|
        it "sort が #{sort.inspect} の場合、新しい順に返す" do
          newer, older = create_articles(2)

          get "/api/articles", params: { sort: }

          expect(response.parsed_body["articles"].pluck("id")).to eq([ newer.id, older.id ])
        end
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

    context "タグの付いた記事の場合" do
      it "tag_names を含む記事を返す" do
        article.update!(tag_names: [ "vue", "rails" ])

        get "/api/articles/#{article.id}"

        expect(response.parsed_body["tag_names"]).to eq([ "rails", "vue" ])
      end
    end

    context "ブックマークされた記事の場合" do
      it "ブックマークの数(bookmarks_count)を含む記事を返す" do
        Bookmark.create!(member:, article:)

        get "/api/articles/#{article.id}"

        expect(response.parsed_body["bookmarks_count"]).to eq(1)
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

    describe "タグ(tag_names)" do
      before { article.update!(tag_names: [ "rails", "vue" ]) }

      context "タグの名前を送った場合" do
        let(:params) { { article: { tag_names: [ "vue", "peach" ] } } }

        it "タグを付け替え、200 と、tag_names を含む記事を返す" do
          patch path, params:, headers:, as: :json

          expect(article.reload.tag_names).to eq([ "peach", "vue" ])
          expect(response).to have_http_status(:ok)
          expect(response.parsed_body).to eq(article_json(article))
        end
      end

      context "タイトルだけを送った場合" do
        let(:params) { { article: { title: "新しいタイトル" } } }

        it "タグを変えない" do
          patch path, params:, headers:, as: :json

          expect(article.reload.tag_names).to eq([ "rails", "vue" ])
        end
      end

      context "空の配列を送った場合" do
        let(:params) { { article: { tag_names: [] } } }

        it "タグをすべて外す" do
          patch path, params:, headers:, as: :json

          expect(article.reload.tag_names).to eq([])
        end
      end

      context "タグの名前が6個の場合" do
        let(:params) { { article: { tag_names: %w[a b c d e f] } } }

        it "422 と、tag_names のエラーを返し、タグを変えない" do
          patch path, params:, headers:, as: :json

          expect(response).to have_http_status(:unprocessable_content)
          expect(response.parsed_body["errors"]).to eq("tag_names" => [ "must be 5 or fewer" ])
          expect(article.reload.tag_names).to eq([ "rails", "vue" ])
        end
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

    context "Authorization header がない場合" do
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
      it "記事を削除し、body なしの 204 を返す" do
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

    context "Authorization header がない場合" do
      let(:headers) { {} }

      it_behaves_like :authentication_failure
    end

    context "別の鍵で署名されている場合" do
      let(:headers) { auth_header(firebase_id_token(uid: "uid-1", key: OpenSSL::PKey::RSA.generate(2048))) }

      it_behaves_like :authentication_failure
    end
  end
end
