import { apiFetch } from '@/api/client'
// 記事の詳細・作成・更新の API が返す記事の項目。Rails の ArticlesController#article_json に合わせる
export type Article = {
  id: number
  title: string
  body: string
  member_id: number
  created_at: string
  updated_at: string
  // タグの名前。名前の順に並んでいる
  tag_names: string[]
  // この記事をブックマークした会員の数
  bookmarks_count: number
}

// 記事の一覧の API が返す記事の項目。本文(body)の代わりに、抜粋(excerpt)を持つ。
export type ArticleSummary = {
  id: number
  title: string
  excerpt: string
  member_id: number
  created_at: string
  updated_at: string
  // タグの名前。名前の順に並んでいる
  tag_names: string[]
  // この記事をブックマークした会員の数
  bookmarks_count: number
}

// 記事の一覧の API が、記事と一緒に返すページの情報
export type PageMeta = {
  page: number
  per_page: number
  total_count: number
  total_pages: number
}

// 422 のときに Rails が返す、項目ごとのエラー。{ title: ["can't be blank"] } の形
export type ArticleErrors = Record<string, string[]>

// 記事の作成と更新の結果。どちらも、成功なら記事、422 なら項目ごとのエラー
export type SaveArticleResult =
  | { ok: true; article: Article }
  | { ok: false; errors: ArticleErrors }

// 記事の一覧を取るときの指定。page はページ番号で、必ず渡す。
// tag はタグの名前、q はキーワード。どちらも、省略したときと null のときは、絞り込まない。
// sort は並び順。asc は古い順で、省略したときと null のときは、新しい順
export type ArticleListParams = {
  page: number
  tag?: string | null
  q?: string | null
  sort?: 'asc' | null
}

// 記事の一覧の、指定したページの記事(Rails が返した順)と、ページの情報を返す。
// tag を指定したときは、そのタグが付いた記事だけを、q を指定したときは、その語を含む記事だけを取る。
// sort に asc を指定したときは古い順に、指定しないときは新しい順に取る
export async function fetchArticles({
  page,
  tag,
  q,
  sort,
}: ArticleListParams): Promise<{ articles: ArticleSummary[]; meta: PageMeta }> {
  // タグとキーワードは日本語や & や + を含むことがあるので、URLSearchParams で、クエリ文字列の1つの値に収まるように変換する
  const query = new URLSearchParams({ page: String(page) })
  if (tag) query.set('tag', tag)
  if (q) query.set('q', q)
  if (sort) query.set('sort', sort)
  const response = await apiFetch(`/api/articles?${query}`)
  if (!response.ok) {
    throw new Error(`記事の一覧を取得できませんでした(${response.status})`)
  }
  return (await response.json()) as { articles: ArticleSummary[]; meta: PageMeta }
}

// 記事を1件取る。404 は「記事がない」なので null で返し、それ以外の失敗はエラーを投げる
export async function fetchArticle(id: string): Promise<Article | null> {
  // id は画面のパスから取る値なので、/ や ? が入っても ID の部分に収まるようにする
  const response = await apiFetch(`/api/articles/${encodeURIComponent(id)}`)
  if (response.status === 404) return null
  if (!response.ok) {
    throw new Error(`記事を取得できませんでした(${response.status})`)
  }
  return (await response.json()) as Article
}

// 記事を作る。422 は会員が直せる失敗なので戻り値で返し、それ以外の失敗はエラーを投げる。
// tag_names を省略すると、Rails はタグを変えない(updateArticle も同じ)
export async function createArticle(input: {
  title: string
  body: string
  tag_names?: string[]
}): Promise<SaveArticleResult> {
  const response = await apiFetch('/api/articles', {
    method: 'POST',
    // これがないと、Rails は body を JSON として読まず、params.expect が 400 を返す
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ article: input }),
  })
  if (response.status === 422) {
    const data = (await response.json()) as { errors: ArticleErrors }
    return { ok: false, errors: data.errors }
  }
  if (!response.ok) {
    throw new Error(`記事を作成できませんでした(${response.status})`)
  }
  return { ok: true, article: (await response.json()) as Article }
}

// 記事を更新する。createArticle と同じく、422 は戻り値で返し、それ以外の失敗はエラーを投げる
export async function updateArticle(
  id: string,
  input: { title: string; body: string; tag_names?: string[] },
): Promise<SaveArticleResult> {
  // id は画面のパスから取る値なので、/ や ? が入っても ID の部分に収まるようにする
  const response = await apiFetch(`/api/articles/${encodeURIComponent(id)}`, {
    method: 'PATCH',
    // これがないと、Rails は body を JSON として読まず、params.expect が 400 を返す
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ article: input }),
  })
  if (response.status === 422) {
    const data = (await response.json()) as { errors: ArticleErrors }
    return { ok: false, errors: data.errors }
  }
  if (!response.ok) {
    throw new Error(`記事を更新できませんでした(${response.status})`)
  }
  return { ok: true, article: (await response.json()) as Article }
}

// 記事を削除する。成功なら Rails は body なしの 204 を返すので、何も返さない。失敗はエラーを投げる
export async function deleteArticle(id: string): Promise<void> {
  // body を送らないので、Content-Type は付けない
  const response = await apiFetch(`/api/articles/${encodeURIComponent(id)}`, { method: 'DELETE' })
  if (!response.ok) {
    throw new Error(`記事を削除できませんでした(${response.status})`)
  }
}
