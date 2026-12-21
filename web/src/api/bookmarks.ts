import { apiFetch } from '@/api/client'
import type { ArticleSummary, PageMeta } from '@/api/articles'

// ブックマーク済みかを返す。Rails は、済みなら 204、未なら 404 を返す。それ以外の失敗はエラーを投げる
export async function fetchBookmarked(articleId: string): Promise<boolean> {
  const response = await apiFetch(bookmarkPath(articleId))
  if (response.status === 204) return true
  if (response.status === 404) return false
  throw new Error(`ブックマーク済みかを取得できませんでした(${response.status})`)
}

// 記事をブックマークし、その記事の新しいブックマークの数を返す。
// すでにブックマークしていたときも、Rails は 200 と今の数を返す。失敗はエラーを投げる
export async function createBookmark(articleId: string): Promise<number> {
  const response = await apiFetch(bookmarkPath(articleId), { method: 'POST' })
  if (!response.ok) {
    throw new Error(`ブックマークできませんでした(${response.status})`)
  }
  return ((await response.json()) as { bookmarks_count: number }).bookmarks_count
}

// ブックマークを外し、その記事の新しいブックマークの数を返す。
// ブックマークしていなかったときも、Rails は 200 と今の数を返す。失敗はエラーを投げる
export async function deleteBookmark(articleId: string): Promise<number> {
  const response = await apiFetch(bookmarkPath(articleId), { method: 'DELETE' })
  if (!response.ok) {
    throw new Error(`ブックマークを外せませんでした(${response.status})`)
  }
  return ((await response.json()) as { bookmarks_count: number }).bookmarks_count
}

// ブックマークの一覧の、指定したページの記事(Rails が返した順。ブックマークした新しい順)と、ページの情報を返す
export async function fetchBookmarks({
  page,
}: {
  page: number
}): Promise<{ articles: ArticleSummary[]; meta: PageMeta }> {
  const response = await apiFetch(`/api/bookmarks?${new URLSearchParams({ page: String(page) })}`)
  if (!response.ok) {
    throw new Error(`ブックマークの一覧を取得できませんでした(${response.status})`)
  }
  return (await response.json()) as { articles: ArticleSummary[]; meta: PageMeta }
}

// 例:
//   bookmarkPath('1')     → '/api/articles/1/bookmark'
//   bookmarkPath('1/2?a') → '/api/articles/1%2F2%3Fa/bookmark'(画面のパスから取る ID が、ID の部分に収まるようにする)
function bookmarkPath(articleId: string): string {
  return `/api/articles/${encodeURIComponent(articleId)}/bookmark`
}
