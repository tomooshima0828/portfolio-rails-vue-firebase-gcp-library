import { describe, it, expect, vi, beforeEach } from 'vitest'

import { apiFetch } from '@/api/client'
import {
  createArticle,
  deleteArticle,
  fetchArticle,
  fetchArticles,
  updateArticle,
} from '../articles'

// apiFetch を偽物に差し替える。ID トークンを付ける処理は client.spec.ts で確かめている
vi.mock('@/api/client', () => ({ apiFetch: vi.fn() }))

const article = {
  id: 1,
  title: 'タイトル',
  body: '本文',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
  tag_names: ['rails', 'vue'],
}

// 一覧の API が返す記事。本文(body)の代わりに、抜粋(excerpt)を持つ
const articleSummary = {
  id: 1,
  title: 'タイトル',
  excerpt: '本文の抜粋',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
  tag_names: ['rails', 'vue'],
}

// 一覧の API が、記事と一緒に返すページの情報
const meta = { page: 2, per_page: 20, total_count: 21, total_pages: 2 }

// 「Rails が、status と body のレスポンスを返した」場面を作る。
// 偽物の apiFetch が、呼ばれたときにこのレスポンスを返すようにする。
// 作るのはレスポンスだけで、Rails の処理(ID トークンの確認、記事を探すこと)は動かない。
// 記事の API を呼ぶ関数から見えるのはレスポンスだけなので、これで足りる。Rails の処理は articles_spec.rb(RSpec)で確認している
function respond(body: unknown, status: number) {
  // 204 のように body を持てないステータスのため、body が null なら body なしにする
  const text = body === null ? null : JSON.stringify(body)
  vi.mocked(apiFetch).mockResolvedValue(new Response(text, { status }))
}

// 最後に apiFetch へ渡されたパスとオプション
function sent() {
  const [path, init = {}] = vi.mocked(apiFetch).mock.lastCall!
  return { path, init, headers: new Headers(init.headers) }
}

describe('fetchArticles', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  // 1ページ目だと、ページ番号を無視して1ページ目を取る誤りを見落とすので、2ページ目で確かめる
  it('指定したページを GET /api/articles?page=N で取り、記事とページの情報を返す', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    expect(await fetchArticles({ page: 2 })).toEqual({ articles: [articleSummary], meta })
    expect(sent().path).toBe('/api/articles?page=2')
    expect(sent().init.method ?? 'GET').toBe('GET')
  })

  it('タグを指定した場合、GET /api/articles?page=N&tag=名前 で取る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, tag: 'rails' })

    expect(sent().path).toBe('/api/articles?page=2&tag=rails')
  })

  // 変換しないと、& でクエリが2つの項目に分かれ、# から後ろはサーバーに届かない
  it('タグに日本語や & や # が入っていても、クエリの1つの値として送る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, tag: 'a&b #テスト' })

    const query = new URLSearchParams(sent().path.split('?')[1])
    expect([...query.keys()]).toEqual(['page', 'tag'])
    expect(query.get('tag')).toBe('a&b #テスト')
  })

  // + を変換せずに送ると、Rails は空白として読み、「N 1」で探してしまう
  it('キーワードを指定した場合、GET /api/articles?page=N&q=キーワード で取り、+ は %2B に変換する', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, q: 'N+1' })

    expect(sent().path).toBe('/api/articles?page=2&q=N%2B1')
  })

  it('キーワードに日本語や空白や & や # が入っていても、クエリの1つの値として送る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, q: 'N+1 &#テスト' })

    const query = new URLSearchParams(sent().path.split('?')[1])
    expect([...query.keys()]).toEqual(['page', 'q'])
    expect(query.get('q')).toBe('N+1 &#テスト')
  })

  it('タグとキーワードの両方を指定した場合、GET /api/articles?page=N&tag=名前&q=キーワード で取る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, tag: 'vue', q: 'Rails' })

    expect(sent().path).toBe('/api/articles?page=2&tag=vue&q=Rails')
  })

  it('並び順に asc を指定した場合、GET /api/articles?page=N&sort=asc で取る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, sort: 'asc' })

    expect(sent().path).toBe('/api/articles?page=2&sort=asc')
  })

  it('タグとキーワードと並び順を指定した場合、GET /api/articles?page=N&tag=名前&q=キーワード&sort=asc で取る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, tag: 'vue', q: 'Rails', sort: 'asc' })

    expect(sent().path).toBe('/api/articles?page=2&tag=vue&q=Rails&sort=asc')
  })

  // 一覧画面は、絞り込まず、新しい順に並べるとき、ルーターから null を受け取って、そのまま渡す
  it('タグとキーワードと並び順が null の場合、GET /api/articles?page=N で取る', async () => {
    respond({ articles: [articleSummary], meta }, 200)

    await fetchArticles({ page: 2, tag: null, q: null, sort: null })

    expect(sent().path).toBe('/api/articles?page=2')
  })

  it('失敗した場合、エラーを投げる', async () => {
    respond({}, 500)

    await expect(fetchArticles({ page: 1 })).rejects.toThrow()
  })
})

describe('createArticle', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('タイトルと本文とタグの名前を JSON にして、POST /api/articles に送る', async () => {
    respond(article, 201)

    await createArticle({ title: 'タイトル', body: '本文', tag_names: ['rails', 'vue'] })

    expect(sent().path).toBe('/api/articles')
    expect(sent().init.method).toBe('POST')
    expect(sent().headers.get('Content-Type')).toBe('application/json')
    expect(JSON.parse(sent().init.body as string)).toEqual({
      article: { title: 'タイトル', body: '本文', tag_names: ['rails', 'vue'] },
    })
  })

  it('保存されたとき、保存した記事を返す', async () => {
    respond(article, 201)

    expect(await createArticle({ title: 'タイトル', body: '本文' })).toEqual({
      ok: true,
      article,
    })
  })

  it('422 の場合、項目ごとのエラーを返す', async () => {
    const errors = { title: ["can't be blank"] }
    respond({ errors }, 422)

    expect(await createArticle({ title: '', body: '本文' })).toEqual({ ok: false, errors })
  })

  it('422 以外の失敗の場合、エラーを投げる', async () => {
    respond({ error: 'unauthorized' }, 401)

    await expect(createArticle({ title: 'タイトル', body: '本文' })).rejects.toThrow()
  })
})

describe('fetchArticle', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('GET /api/articles/:id が返した記事を返す', async () => {
    respond(article, 200)

    expect(await fetchArticle('1')).toEqual(article)
    expect(sent().path).toBe('/api/articles/1')
    expect(sent().init.method ?? 'GET').toBe('GET')
  })

  it('404 の場合、null を返す', async () => {
    respond({ error: 'not_found' }, 404)

    expect(await fetchArticle('1')).toBeNull()
  })

  it('404 以外の失敗の場合、エラーを投げる', async () => {
    respond({}, 500)

    await expect(fetchArticle('1')).rejects.toThrow()
  })

  // ID は画面のパスから取るので、会員がアドレス欄で変えられる。別の API のパスにならないようにする
  it('ID に / や ? が入っていても、ID の部分として送る', async () => {
    respond(article, 200)

    await fetchArticle('a/b?c')

    expect(sent().path).toBe('/api/articles/a%2Fb%3Fc')
  })
})

describe('updateArticle', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('タイトルと本文とタグの名前を JSON にして、PATCH /api/articles/:id に送る', async () => {
    respond(article, 200)

    await updateArticle('1', { title: 'タイトル', body: '本文', tag_names: ['rails', 'vue'] })

    expect(sent().path).toBe('/api/articles/1')
    expect(sent().init.method).toBe('PATCH')
    expect(sent().headers.get('Content-Type')).toBe('application/json')
    expect(JSON.parse(sent().init.body as string)).toEqual({
      article: { title: 'タイトル', body: '本文', tag_names: ['rails', 'vue'] },
    })
  })

  it('更新されたとき、更新後の記事を返す', async () => {
    respond(article, 200)

    expect(await updateArticle('1', { title: 'タイトル', body: '本文' })).toEqual({
      ok: true,
      article,
    })
  })

  it('422 の場合、項目ごとのエラーを返す', async () => {
    const errors = { title: ["can't be blank"] }
    respond({ errors }, 422)

    expect(await updateArticle('1', { title: '', body: '本文' })).toEqual({ ok: false, errors })
  })

  it('422 以外の失敗(404 など)の場合、エラーを投げる', async () => {
    respond({ error: 'not_found' }, 404)

    await expect(updateArticle('1', { title: 'タイトル', body: '本文' })).rejects.toThrow()
  })

  it('ID に / や ? が入っていても、ID の部分として送る', async () => {
    respond(article, 200)

    await updateArticle('a/b?c', { title: 'タイトル', body: '本文' })

    expect(sent().path).toBe('/api/articles/a%2Fb%3Fc')
  })
})

describe('deleteArticle', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('DELETE /api/articles/:id に送り、204 なら正常に終わる', async () => {
    respond(null, 204)

    await expect(deleteArticle('1')).resolves.toBeUndefined()
    expect(sent().path).toBe('/api/articles/1')
    expect(sent().init.method).toBe('DELETE')
  })

  it('失敗(404 など)の場合、エラーを投げる', async () => {
    respond({ error: 'not_found' }, 404)

    await expect(deleteArticle('1')).rejects.toThrow()
  })

  it('ID に / や ? が入っていても、ID の部分として送る', async () => {
    respond(null, 204)

    await deleteArticle('a/b?c')

    expect(sent().path).toBe('/api/articles/a%2Fb%3Fc')
  })
})
