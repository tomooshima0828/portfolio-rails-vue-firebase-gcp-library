import { apiFetch } from '@/api/client'
// GET /api/articles と GET /api/articles/:id が返す記事の項目。Rails の ArticlesController#article_json に合わせる
export type Article = {
  id: number
  title: string
  body: string
  member_id: number
  created_at: string
  updated_at: string
}

// 422 のときに Rails が返す、項目ごとのエラー。{ title: ["can't be blank"] } の形
export type ArticleErrors = Record<string, string[]>

// 記事の作成と更新の結果。どちらも、成功なら記事、422 なら項目ごとのエラー
export type SaveArticleResult =
  | { ok: true; article: Article }
  | { ok: false; errors: ArticleErrors }

// 記事の一覧を、Rails が返した順(新しい順)で返す
export async function fetchArticles(): Promise<Article[]> {
  const response = await apiFetch('/api/articles')
  if (!response.ok) {
    throw new Error(`記事の一覧を取得できませんでした(${response.status})`)
  }
  const data = (await response.json()) as { articles: Article[] }
  return data.articles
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

// 記事を作る。422 は会員が直せる失敗なので戻り値で返し、それ以外の失敗はエラーを投げる
export async function createArticle(input: {
  title: string
  body: string
}): Promise<SaveArticleResult> {
  const response = await apiFetch('/api/articles', {
    method: 'POST',
    // これがないと、Rails は本文を JSON として読まず、params.expect が 400 を返す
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
  input: { title: string; body: string },
): Promise<SaveArticleResult> {
  // id は画面のパスから取る値なので、/ や ? が入っても ID の部分に収まるようにする
  const response = await apiFetch(`/api/articles/${encodeURIComponent(id)}`, {
    method: 'PATCH',
    // これがないと、Rails は本文を JSON として読まず、params.expect が 400 を返す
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

// 記事を削除する。成功なら Rails は本文なしの 204 を返すので、何も返さない。失敗はエラーを投げる
export async function deleteArticle(id: string): Promise<void> {
  // 本文を送らないので、Content-Type は付けない
  const response = await apiFetch(`/api/articles/${encodeURIComponent(id)}`, { method: 'DELETE' })
  if (!response.ok) {
    throw new Error(`記事を削除できませんでした(${response.status})`)
  }
}
