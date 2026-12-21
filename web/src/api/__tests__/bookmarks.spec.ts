import { describe, it, expect, vi, beforeEach } from 'vitest'

import { apiFetch } from '@/api/client'
import { createBookmark, deleteBookmark, fetchBookmarked, fetchBookmarks } from '../bookmarks'

// apiFetch を偽物に差し替える。ID トークンを付ける処理は client.spec.ts で確かめている
vi.mock('@/api/client', () => ({ apiFetch: vi.fn() }))

// ブックマークの一覧の API が返す記事。記事の一覧の API と同じ形
const articleSummary = {
  id: 1,
  title: 'タイトル',
  excerpt: '本文の抜粋',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
  tag_names: ['rails', 'vue'],
  bookmarks_count: 3,
}

// ブックマークの一覧の API が、記事と一緒に返すページの情報
const meta = { page: 2, per_page: 20, total_count: 21, total_pages: 2 }

// 「Rails が、status と body のレスポンスを返した」場面を作る(articles.spec.ts と同じ)。
// Rails の処理は bookmarks_spec.rb(RSpec)で確認している
function respond(body: unknown, status: number) {
  // 204 のように body を持てないステータスのため、body が null なら body なしにする
  const text = body === null ? null : JSON.stringify(body)
  vi.mocked(apiFetch).mockResolvedValue(new Response(text, { status }))
}

// 最後に apiFetch へ渡されたパスとオプション
function sent() {
  const [path, init = {}] = vi.mocked(apiFetch).mock.lastCall!
  return { path, init }
}

describe('fetchBookmarked', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('GET /api/articles/:id/bookmark が 204 の場合、true を返す', async () => {
    respond(null, 204)

    expect(await fetchBookmarked('1')).toBe(true)
    expect(sent().path).toBe('/api/articles/1/bookmark')
    expect(sent().init.method ?? 'GET').toBe('GET')
  })

  it('404 の場合、false を返す', async () => {
    respond({ error: 'not_found' }, 404)

    expect(await fetchBookmarked('1')).toBe(false)
  })

  it('204 と 404 以外の場合、エラーを投げる', async () => {
    respond({ error: 'unauthorized' }, 401)

    await expect(fetchBookmarked('1')).rejects.toThrow()
  })

  it('ID に / や ? が入っていても、ID の部分として送る', async () => {
    respond(null, 204)

    await fetchBookmarked('1/2?a')

    expect(sent().path).toBe('/api/articles/1%2F2%3Fa/bookmark')
  })
})

describe('createBookmark', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('POST /api/articles/:id/bookmark に送り、API が返した bookmarks_count を返す', async () => {
    respond({ bookmarks_count: 4 }, 201)

    expect(await createBookmark('1')).toBe(4)
    expect(sent().path).toBe('/api/articles/1/bookmark')
    expect(sent().init.method).toBe('POST')
  })

  // すでにブックマークしていた場合、API は 201 ではなく 200 を返す
  it('200 の場合も、API が返した bookmarks_count を返す', async () => {
    respond({ bookmarks_count: 3 }, 200)

    expect(await createBookmark('1')).toBe(3)
  })

  it('失敗した場合、エラーを投げる', async () => {
    respond({ error: 'not_found' }, 404)

    await expect(createBookmark('1')).rejects.toThrow()
  })

  it('ID に / や ? が入っていても、ID の部分として送る', async () => {
    respond({ bookmarks_count: 4 }, 201)

    await createBookmark('1/2?a')

    expect(sent().path).toBe('/api/articles/1%2F2%3Fa/bookmark')
  })
})

describe('deleteBookmark', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('DELETE /api/articles/:id/bookmark に送り、API が返した bookmarks_count を返す', async () => {
    respond({ bookmarks_count: 2 }, 200)

    expect(await deleteBookmark('1')).toBe(2)
    expect(sent().path).toBe('/api/articles/1/bookmark')
    expect(sent().init.method).toBe('DELETE')
  })

  it('失敗した場合、エラーを投げる', async () => {
    respond({ error: 'not_found' }, 404)

    await expect(deleteBookmark('1')).rejects.toThrow()
  })

  it('ID に / や ? が入っていても、ID の部分として送る', async () => {
    respond({ bookmarks_count: 2 }, 200)

    await deleteBookmark('1/2?a')

    expect(sent().path).toBe('/api/articles/1%2F2%3Fa/bookmark')
  })
})

describe('fetchBookmarks', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  // 1ページ目だと、ページ番号を無視して1ページ目を取る誤りを見落とすので、2ページ目で確かめる
  it('指定したページを GET /api/bookmarks?page=N で取り、記事とページの情報を返す', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    expect(await fetchBookmarks({ page: 2 })).toEqual({ articles: [articleSummary], meta })
    expect(sent().path).toBe('/api/bookmarks?page=2')
    expect(sent().init.method ?? 'GET').toBe('GET')
  })

  it('失敗した場合、エラーを投げる', async () => {
    respond({ error: 'unauthorized' }, 401)

    await expect(fetchBookmarks({ page: 1 })).rejects.toThrow()
  })
})
