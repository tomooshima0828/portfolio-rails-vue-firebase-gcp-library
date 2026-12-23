-- 記事の一覧の API(GET /api/articles)が実行する SQL を、EXPLAIN (ANALYZE, BUFFERS) で計測する(Issue #61、docs/specs/061-index-tuning.md)。
-- 一覧の API は、1回のリクエストで、件数を数える SQL(COUNT)と、そのページの記事を取る SQL の2本を実行するので、ケースごとに両方を計測する。
--
-- SQL は、開発用の API にリクエストを送り、log/development.log に出た SQL を写した(末尾のコメント /*…*/ は除いた)。
-- 次の SQL は、記事の件数が増えても遅くならないので、計測しない。
--   タグを名前で探す SQL(tags の name の一意のインデックスで1行を探す)
--   ページの記事のタグをまとめて読む SQL(ページの 20件の id で探す)
--
-- 実行のしかた(リポジトリの直下で。4回実行し、1回目は捨て、続く3回の Execution Time の中央値を取る):
--   docker compose exec -T db psql -U postgres -d api_development < api/script/performance/articles_explain.sql
-- 見出しと時間だけを見るとき:
--   docker compose exec -T db psql -U postgres -d api_development < api/script/performance/articles_explain.sql | grep -E '^===|Execution Time'

-- DB が実行計画を選ぶための統計を、今のデータで作り直す
ANALYZE articles;
ANALYZE article_tags;

-- タグの id は DB ごとに違うので、名前から探して、psql の変数 :rails_tag_id に入れる
SELECT id AS rails_tag_id FROM tags WHERE name = 'rails' \gset

\echo '=== L1 一覧の1ページ目(GET /api/articles):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles";
\echo '=== L1 一覧の1ページ目(GET /api/articles):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 0;

\echo '=== L2 一覧の深いページ(GET /api/articles?page=5000):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles";
\echo '=== L2 一覧の深いページ(GET /api/articles?page=5000):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 99980;

\echo '=== T1 タグの絞り込み(GET /api/articles?tag=rails):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles" INNER JOIN "article_tags" ON "article_tags"."article_id" = "articles"."id" WHERE "article_tags"."tag_id" = :rails_tag_id;
\echo '=== T1 タグの絞り込み(GET /api/articles?tag=rails):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" INNER JOIN "article_tags" ON "article_tags"."article_id" = "articles"."id" WHERE "article_tags"."tag_id" = :rails_tag_id ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 0;

\echo '=== S1 検索・2文字の語・合う記事がある(GET /api/articles?q=署名):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles" WHERE (articles.title ILIKE '%署名%' OR articles.body ILIKE '%署名%');
\echo '=== S1 検索・2文字の語・合う記事がある(GET /api/articles?q=署名):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" WHERE (articles.title ILIKE '%署名%' OR articles.body ILIKE '%署名%') ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 0;

\echo '=== S2 検索・3文字以上の語・合う記事がある(GET /api/articles?q=インデックス):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles" WHERE (articles.title ILIKE '%インデックス%' OR articles.body ILIKE '%インデックス%');
\echo '=== S2 検索・3文字以上の語・合う記事がある(GET /api/articles?q=インデックス):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" WHERE (articles.title ILIKE '%インデックス%' OR articles.body ILIKE '%インデックス%') ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 0;

\echo '=== S3 検索・2文字の語・合う記事がない(GET /api/articles?q=索引):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles" WHERE (articles.title ILIKE '%索引%' OR articles.body ILIKE '%索引%');
\echo '=== S3 検索・2文字の語・合う記事がない(GET /api/articles?q=索引):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" WHERE (articles.title ILIKE '%索引%' OR articles.body ILIKE '%索引%') ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 0;

\echo '=== S4 検索・3文字以上の語・合う記事がない(GET /api/articles?q=トランザクション):件数'
EXPLAIN (ANALYZE, BUFFERS) SELECT COUNT(*) FROM "articles" WHERE (articles.title ILIKE '%トランザクション%' OR articles.body ILIKE '%トランザクション%');
\echo '=== S4 検索・3文字以上の語・合う記事がない(GET /api/articles?q=トランザクション):ページの記事'
EXPLAIN (ANALYZE, BUFFERS) SELECT "articles".* FROM "articles" WHERE (articles.title ILIKE '%トランザクション%' OR articles.body ILIKE '%トランザクション%') ORDER BY "articles"."created_at" DESC, "articles"."id" DESC LIMIT 20 OFFSET 0;
