# 計測用の記事を入れる・消す。記事が多いときの一覧と検索の SQL を計測するために、ローカルだけで使う
# (Issue #61、docs/specs/061-index-tuning.md)。本番では止まる。
#
#   bin/rails performance:load_articles             → 計測用の会員の記事を 100,000件入れる
#   COUNT=1000 bin/rails performance:load_articles  → 1,000件入れる
#   bin/rails performance:delete_articles           → 計測用の会員と、その記事を消す
namespace :performance do
  desc "計測用の記事を入れる(COUNT 件。省略すると 100,000件)"
  task load_articles: :environment do
    abort "本番では実行できません" if Rails.env.production?

    count = Integer(ENV.fetch("COUNT", "100000"), 10)

    # 複製のもとは、先に bin/rails db:seed で DB に入れてある、サンプルの会員の記事(45件)だけ。このタスクは seed を実行しない。
    # 手で書いた記事が混ざると、語の出てくる割合が変わるため、サンプルの会員の記事に限る
    sources = Article.joins(:member).where(members: { firebase_uid: "sample-member" }).includes(:tags).order(:id).to_a
    abort "サンプルの記事がありません。先に bin/rails db:seed を実行してください" if sources.empty?

    ActiveRecord::Base.transaction do
      member = Member.find_or_create_by!(firebase_uid: "performance-member")
      abort "計測用の記事がすでにあります。入れ直すときは、先に bin/rails performance:delete_articles を実行してください" if member.articles.exists?

      # 1件目を count 分前の投稿にし、1件ごとに1分ずつ新しくする。最後の記事が、ほぼ今の投稿になる
      first_created_at = count.minutes.ago

      # 1件ずつ create! せず、1,000件ずつ insert_all! で入れる。バリデーションとコールバック(タグの保存)は通らないので、
      # 記事とタグのつながりの行は、自分で入れる
      count.times.each_slice(1000) do |numbers|
        article_rows = numbers.map do |i|
          source = sources[i % sources.size]
          created_at = first_created_at + i.minutes
          { member_id: member.id, title: "#{source.title} ##{i + 1}", body: source.body, created_at:, updated_at: created_at }
        end
        # PostgreSQL の RETURNING は、入れた行の順に id を返すので、numbers と順番が対応する
        article_ids = Article.insert_all!(article_rows, returning: :id).rows.flatten

        article_tag_rows = article_ids.zip(numbers).flat_map do |article_id, i|
          sources[i % sources.size].tags.map { |tag| { article_id:, tag_id: tag.id } }
        end
        ArticleTag.insert_all!(article_tag_rows) if article_tag_rows.any?
      end
    end

    puts "計測用の記事を #{count}件入れました"
  end

  desc "計測用の会員と、その会員の記事を消す"
  task delete_articles: :environment do
    abort "本番では実行できません" if Rails.env.production?

    member = Member.find_by(firebase_uid: "performance-member")
    next puts("計測用の記事はありません") unless member

    deleted_count = ActiveRecord::Base.transaction do
      # 外部キーがあるので、記事を指す行(タグとのつながり、ブックマーク)を先に消す。
      # 画面で計測用の記事をブックマークしていることもあるので、ブックマークも消す
      articles = Article.where(member:)
      ArticleTag.where(article_id: articles.select(:id)).delete_all
      Bookmark.where(article_id: articles.select(:id)).delete_all
      # member.articles.delete_all は、記事を消さずに member_id を空にしようとするので、Article.where で消す
      articles.delete_all.tap { member.destroy! }
    end

    puts "計測用の記事を #{deleted_count}件消しました"
  end
end
