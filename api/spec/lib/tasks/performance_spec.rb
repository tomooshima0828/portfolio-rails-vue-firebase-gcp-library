require "rails_helper"
require "rake"

# lib/tasks/performance.rake の、計測用の記事を入れる・消す rake タスク(Issue #61)。
# テストでは、サンプルの記事(db/seeds.rb の 45件)を入れてから実行する
RSpec.describe "計測用の記事の rake タスク(lib/tasks/performance.rake)" do
  before(:all) do
    Rails.application.load_tasks unless Rake::Task.task_defined?("performance:load_articles")
  end

  let(:performance_member) { Member.find_by(firebase_uid: "performance-member") }
  let(:sample_articles) { Member.find_by!(firebase_uid: "sample-member").articles.order(:id).to_a }

  # invoke は、同じタスクを1回しか実行しないので、何度でも実行できる execute を使う
  def run_task(name)
    Rake::Task[name].execute
  end

  # サンプルの記事ごとの、タグの名前の並び。読み込み済みの値を使わないように、毎回 DB から読む
  def sample_tag_names
    Member.find_by!(firebase_uid: "sample-member").articles.includes(:tags).order(:id).map(&:tag_names)
  end

  def stub_production
    allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
  end

  describe "performance:load_articles" do
    # 件数は COUNT で渡す。45件のサンプルを2周する件数にする
    around do |example|
      ENV["COUNT"] = "90"
      example.run
    ensure
      ENV.delete("COUNT")
    end

    it "計測用の会員を作り、サンプルの記事を順に複製して、COUNT 件の記事を入れる" do
      Rails.application.load_seed

      expect { run_task("performance:load_articles") }.to output(/90件/).to_stdout

      articles = performance_member.articles.includes(:tags).order(:created_at).to_a
      expect(articles.size).to eq(90)
      expect(articles.map(&:body)).to eq((sample_articles + sample_articles).map(&:body))
      expect(articles.map(&:tag_names)).to eq((sample_articles + sample_articles).map(&:tag_names))
      expect(articles[0].title).to eq("#{sample_articles[0].title} #1")
      expect(articles[45].title).to eq("#{sample_articles[0].title} #46")
    end

    it "投稿日時を、1件ごとに1分ずつずらす" do
      Rails.application.load_seed

      expect { run_task("performance:load_articles") }.to output.to_stdout

      created_ats = performance_member.articles.order(:id).pluck(:created_at)
      expect(created_ats.each_cons(2).map { |older, newer| newer - older }).to all(eq(60))
    end

    # 語の出てくる割合を、サンプルの記事と同じに保つため
    it "サンプルの会員ではない会員の記事は、複製しない" do
      Rails.application.load_seed
      Member.create!(firebase_uid: "local-member").articles.create!(title: "手で書いた記事", body: "手で書いた本文")

      expect { run_task("performance:load_articles") }.to output.to_stdout

      expect(performance_member.articles.where(body: "手で書いた本文")).to be_empty
    end

    it "計測用の記事がすでにある場合、記事を入れずに止まる" do
      Rails.application.load_seed
      expect { run_task("performance:load_articles") }.to output.to_stdout

      expect { run_task("performance:load_articles") }
        .to raise_error(SystemExit).and output(/performance:delete_articles/).to_stderr
      expect(performance_member.articles.count).to eq(90)
    end

    it "サンプルの会員の記事がない場合、記事を入れずに、db:seed を求めて止まる" do
      expect { run_task("performance:load_articles") }
        .to raise_error(SystemExit).and output(/db:seed/).to_stderr
      expect(Article.count).to eq(0)
    end

    it "本番では、DB を変えずに止まる" do
      Rails.application.load_seed
      stub_production

      expect { run_task("performance:load_articles") }
        .to raise_error(SystemExit).and output(/本番/).to_stderr
      expect(performance_member).to be_nil
    end
  end

  describe "performance:delete_articles" do
    around do |example|
      ENV["COUNT"] = "90"
      example.run
    ensure
      ENV.delete("COUNT")
    end

    before do
      Rails.application.load_seed
      expect { run_task("performance:load_articles") }.to output.to_stdout
    end

    it "計測用の会員と、その会員の記事と、記事とタグのつながりの行を消し、サンプルの記事とタグは残す" do
      performance_article_ids = performance_member.articles.ids
      tag_names = sample_tag_names
      tag_count = Tag.count

      expect { run_task("performance:delete_articles") }.to output(/90件/).to_stdout

      expect(Member.where(firebase_uid: "performance-member")).to be_empty
      expect(Article.where(id: performance_article_ids)).to be_empty
      expect(ArticleTag.where(article_id: performance_article_ids)).to be_empty
      expect(sample_tag_names).to eq(tag_names)
      expect(Tag.count).to eq(tag_count)
    end

    it "本番では、DB を変えずに止まる" do
      stub_production

      expect { run_task("performance:delete_articles") }
        .to raise_error(SystemExit).and output(/本番/).to_stderr
      expect(performance_member.articles.count).to eq(90)
    end
  end
end
