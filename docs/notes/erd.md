# テーブルと関連の全体像(ERD)

Rails(PostgreSQL)のテーブルが、どうつながるかを1枚で見るためのメモ。

- テーブル、関連(1対多、多対多)、カラムを描く。カラムを決めた理由や制約の詳細は、各 Issue の仕様書と [architecture.md](../architecture.md) の「データモデル」にある
- 「予定」のテーブルは、まだ決まっていない。名前だけを描き、カラムは描かない。名前も関連も、その Issue の仕様書で決まったら、このメモを直す
- マイグレーションを書いたら、同じ PR の中で、マイグレーションの次にこのメモを直す(テーブルを足したとき、カラムや関連を変えたときのどれも)

## 図

```mermaid
erDiagram
  members ||--o{ articles : "書く"
  articles ||--o{ article_tags : "付く"
  tags ||--o{ article_tags : "付く"
  members ||--o{ bookmarks : "する"
  articles ||--o{ bookmarks : "される"

  members {
    bigint id PK
    string firebase_uid UK
  }
  articles {
    bigint id PK
    bigint member_id FK
    string title
    text body
    integer bookmarks_count "ブックマークの数。既定値は 0"
  }
  tags {
    bigint id PK
    string name UK
  }
  article_tags {
    bigint id PK
    bigint article_id FK "tag_id との組で一意"
    bigint tag_id FK "article_id との組で一意"
  }
  bookmarks {
    bigint id PK
    bigint member_id FK "article_id との組で一意"
    bigint article_id FK "member_id との組で一意"
  }
```

記号の読み方:`||` は「ちょうど1つ」、`o{` は「0個以上」。たとえば `members ||--o{ articles` は、「記事1件には、書いた会員がちょうど1人いる。会員1人は、記事を0件以上持つ」と読む。

カラムの印:`PK` は主キー、`FK` は外部キー(ほかのテーブルの `id` を指す)、`UK` は一意のインデックス(同じ値の行を2つ作れない)。

- すべてのテーブルに `created_at` と `updated_at` があるが、図では省く
- 図に描いたカラムは、すべて必須(`null: false`)
- `articles` は、`member_id` のほかに、一覧と検索を速くするインデックスが2つある([ADR 0012](../adr/0012-article-indexes.md))。新しい順に並べるための (`created_at`, `id`) と、3文字以上の語を探すための `title` と `body`(拡張 pg_trgm の GIN)
- `article_tags` は、`article_id` と `tag_id` の組に一意のインデックスがある(同じ記事に同じタグを二重に付けない)。`tag_id` だけのインデックスもある
- `bookmarks` は、`member_id` と `article_id` の組に一意のインデックスがある(同じ会員が同じ記事を二重にブックマークしない)。`article_id` だけのインデックスもある

## テーブルの一覧

| テーブル | 何を表すか | 状態 |
|---|---|---|
| `members` | 会員。Firebase の uid だけを持つ | 作った(Issue #8) |
| `articles` | 記事。書いた会員を持つ | 作った(Issue #9) |
| `tags` | タグ。名前は小文字にそろえる | 作った(Issue #57) |
| `article_tags` | 記事とタグをつなぐ | 作った(Issue #57) |
| `bookmarks` | 会員が記事をブックマークしたこと | 作った(Issue #59) |

## 図に描いていないこと

- **タグは多対多**:記事1件に複数のタグが付き、タグ1つは複数の記事に付く。多対多は、2つのテーブルを直接つなげないので、間に `article_tags` を置く
- **ブックマークも、会員と記事の多対多**:`bookmarks` が間をつなぐ。会員1人は記事を0件以上ブックマークでき、記事1件は0人以上の会員にブックマークされる
- **ブックマークの数は、`articles` にも持つ(counter cache)**:`articles.bookmarks_count` は、Rails が `bookmarks` の行を足すたびに1増やし、消すたびに1減らす。一覧画面で記事ごとに `bookmarks` の行を数える SQL を実行せずに、数を表示するため(Issue #59)
- **サムネイル画像**:Active Storage が、自分のテーブル(`active_storage_blobs`、`active_storage_attachments` など)を作って画像とのつながりを持つ。そのため、`articles` にカラムは足さない見込み(フェーズ5、Issue #60)
- **コメントとリアクション**:PostgreSQL ではなく Firestore に置く([architecture.md](../architecture.md) の「機能一覧」)。Firestore の文書が、PostgreSQL の記事の `id` と、会員の Firebase の uid を持って、記事と会員を指す見込み(フェーズ5)。2つのデータベースをまたぐので、外部キーで守ることはできない
