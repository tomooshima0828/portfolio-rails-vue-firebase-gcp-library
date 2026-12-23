import { describe, it, expect, vi, beforeEach } from 'vitest'
import { flushPromises, mount, RouterLinkStub, type VueWrapper } from '@vue/test-utils'
import { createPinia } from 'pinia'
import type { User } from 'firebase/auth'

import { fetchArticles, type ArticleSummary, type PageMeta } from '@/api/articles'
import ArticleListView from '../ArticleListView.vue'

// Firebase の SDK を偽物に差し替える。ストアがログイン状態を受け取る入口(App.spec.ts と同じ)
// vi.mock は import より先に動くので、偽物は vi.hoisted で先に作っておく
const firebaseAuth = vi.hoisted(() => ({
  onAuthStateChanged: vi.fn(),
  signInWithPopup: vi.fn(),
  signOut: vi.fn(),
  GoogleAuthProvider: class {},
}))
vi.mock('firebase/auth', () => firebaseAuth)
vi.mock('@/firebase', () => ({ auth: { name: 'fake-auth' } }))

// 記事の API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは articles.spec.ts で確かめている
vi.mock('@/api/articles', () => ({ fetchArticles: vi.fn() }))

// 画面を移す頼み(router.push)を受け取る偽物。検索したときに、どこへ移ろうとしたかだけを見る
const push = vi.hoisted(() => vi.fn())
vi.mock('vue-router', () => ({ useRouter: () => ({ push }) }))

// API が返す順(新しい順)の記事
const articles: ArticleSummary[] = [
  {
    id: 2,
    title: '新しい記事',
    excerpt: '新しい記事の抜粋',
    member_id: 1,
    created_at: '2026-11-07T10:00:00.000Z',
    updated_at: '2026-11-07T10:00:00.000Z',
    tag_names: [],
    bookmarks_count: 0,
  },
  {
    id: 1,
    title: '古い記事',
    excerpt: '古い記事の抜粋',
    member_id: 1,
    created_at: '2026-11-06T10:00:00.000Z',
    updated_at: '2026-11-06T10:00:00.000Z',
    tag_names: [],
    bookmarks_count: 0,
  },
]

// 偽物の fetchArticles が、記事 items と、ページの情報を返すようにする。
// ページの情報は、指定しなかった項目を「全1ページの1ページ目」にする
function respond(items: ArticleSummary[], meta: Partial<PageMeta> = {}) {
  vi.mocked(fetchArticles).mockResolvedValue({
    articles: items,
    meta: { page: 1, per_page: 20, total_count: items.length, total_pages: 1, ...meta },
  })
}

// ストアが onAuthStateChanged に登録した関数を呼んで、Firebase からの知らせを再現する
async function notifyAuthState(user: User | null) {
  const listener = firebaseAuth.onAuthStateChanged.mock.lastCall?.[1]
  listener(user)
  await flushPromises()
}

// ページ番号、タグ、キーワード、並び順は、本物の画面では router が URL の ?page=、?tag=、?q=、?sort= から渡す。ここでは props で直接渡す。
// 省略したものは、1ページ目、絞り込まない(null)、新しい順(null)にする。
// RouterLink は、本物の router なしで描けるように、行き先(to)だけを持つ偽物にする
async function mountView({
  page = 1,
  tag = null,
  q = null,
  sort = null,
}: { page?: number; tag?: string | null; q?: string | null; sort?: 'asc' | null } = {}) {
  const wrapper = mount(ArticleListView, {
    props: { page, tag, q, sort },
    global: { plugins: [createPinia()], stubs: { RouterLink: RouterLinkStub } },
  })
  // fetchArticles の結果を待つ
  await flushPromises()
  return wrapper
}

// 表示の文字で、リンクを探す。「前へ」「次へ」など
function linkByText(wrapper: VueWrapper, text: string) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.text() === text)
}

// 「記事を書く」のリンク。記事のタイトルもリンクなので、行き先で探す
function newArticleLink(wrapper: VueWrapper) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.props('to') === '/articles/new')
}

const member = { uid: 'uid-1' } as User

describe('ArticleListView', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    respond(articles)
  })

  it('記事のタイトル、抜粋、投稿日時を、API が返した順に表示する', async () => {
    const wrapper = await mountView()

    const items = wrapper.findAll('article')
    expect(items).toHaveLength(2)
    expect(items[0]!.text()).toContain('新しい記事')
    expect(items[0]!.text()).toContain('新しい記事の抜粋')
    // Rails は UTC で返す。画面は日本時間で出す
    expect(items[0]!.text()).toContain('2026/11/7 19:00:00')
    expect(items[1]!.text()).toContain('古い記事')
  })

  // 記事ごとに違う数にし、ほかの記事の数を表示する誤りを見つける
  it('記事ごとに、ブックマークの数を「ブックマーク 3」のように表示する', async () => {
    respond([
      { ...articles[0]!, bookmarks_count: 3 },
      { ...articles[1]!, bookmarks_count: 0 },
    ])

    const wrapper = await mountView()

    const items = wrapper.findAll('article')
    expect(items[0]!.text()).toContain('ブックマーク 3')
    expect(items[1]!.text()).toContain('ブックマーク 0')
  })

  it('記事のタイトルを、その記事の詳細画面へのリンクにする', async () => {
    const wrapper = await mountView()

    const items = wrapper.findAll('article')
    const firstLink = items[0]!.findComponent(RouterLinkStub)
    expect(firstLink.text()).toBe('新しい記事')
    expect(firstLink.props('to')).toBe('/articles/2')
    const secondLink = items[1]!.findComponent(RouterLinkStub)
    expect(secondLink.text()).toBe('古い記事')
    expect(secondLink.props('to')).toBe('/articles/1')
  })

  it('受け取ったページ番号で、記事の一覧を取る', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    await mountView({ page: 2 })

    expect(fetchArticles).toHaveBeenCalledWith({ page: 2, tag: null, q: null, sort: null })
  })

  it('今のページと全ページ数を表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    const wrapper = await mountView({ page: 2 })

    expect(wrapper.text()).toContain('2 / 3 ページ')
  })

  it('2ページ目以降では、前のページへの「前へ」のリンクを表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    const wrapper = await mountView({ page: 2 })

    expect(linkByText(wrapper, '前へ')?.props('to')).toEqual({ path: '/', query: { page: 1 } })
  })

  it('1ページ目では、「前へ」のリンクを表示しない', async () => {
    respond(articles, { page: 1, total_pages: 3 })

    const wrapper = await mountView({ page: 1 })

    expect(linkByText(wrapper, '前へ')).toBeUndefined()
  })

  it('最後のページより前では、次のページへの「次へ」のリンクを表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    const wrapper = await mountView({ page: 2 })

    expect(linkByText(wrapper, '次へ')?.props('to')).toEqual({ path: '/', query: { page: 3 } })
  })

  it('最後のページでは、「次へ」のリンクを表示しない', async () => {
    respond(articles, { page: 3, total_pages: 3 })

    const wrapper = await mountView({ page: 3 })

    expect(linkByText(wrapper, '次へ')).toBeUndefined()
  })

  // 「次へ」で / から /?page=2 に移るとき、router は画面を作り直さず、props の page だけを変える。setProps でそれを再現する
  it('表示中にページ番号が変わったとき、そのページの記事を取り直して表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })
    const wrapper = await mountView({ page: 2 })
    const thirdPage = [{ ...articles[1]!, id: 3, title: '3ページ目の記事' }]
    respond(thirdPage, { page: 3, total_pages: 3 })

    await wrapper.setProps({ page: 3 })
    await flushPromises()

    expect(fetchArticles).toHaveBeenLastCalledWith({ page: 3, tag: null, q: null, sort: null })
    const items = wrapper.findAll('article')
    expect(items).toHaveLength(1)
    expect(items[0]!.text()).toContain('3ページ目の記事')
    expect(wrapper.text()).toContain('3 / 3 ページ')
  })

  it('記事が1件もない場合、「記事はまだありません」と表示し、ページの表示と「前へ」「次へ」を表示しない', async () => {
    respond([], { total_count: 0, total_pages: 0 })

    const wrapper = await mountView()

    expect(wrapper.findAll('article')).toHaveLength(0)
    expect(wrapper.text()).toContain('記事はまだありません')
    // ページの表示と「前へ」「次へ」は、nav の中にまとめて置く
    expect(wrapper.find('nav').exists()).toBe(false)
  })

  it('記事はあるが、開いたページに記事がない場合、「このページには記事がありません」と、1ページ目へのリンクを表示する', async () => {
    respond([], { page: 5, total_count: 21, total_pages: 2 })

    const wrapper = await mountView({ page: 5 })

    expect(wrapper.text()).toContain('このページには記事がありません')
    expect(linkByText(wrapper, '1ページ目へ')?.props('to')).toEqual({ path: '/', query: {} })
    expect(wrapper.find('nav').exists()).toBe(false)
  })

  describe('タグ', () => {
    it('記事ごとに、タグを、そのタグで絞り込んだ一覧へのリンクとして表示する', async () => {
      respond([{ ...articles[0]!, tag_names: ['rails', 'vue'] }])

      const wrapper = await mountView()

      const item = wrapper.find('article')
      expect(linkByText(wrapper, 'rails')?.props('to')).toEqual({ path: '/', query: { tag: 'rails' } })
      expect(linkByText(wrapper, 'vue')?.props('to')).toEqual({ path: '/', query: { tag: 'vue' } })
      expect(item.text()).toContain('rails')
      expect(item.text()).toContain('vue')
    })

    it('受け取ったタグで、記事の一覧を取る', async () => {
      await mountView({ tag: 'rails' })

      expect(fetchArticles).toHaveBeenCalledWith({ page: 1, tag: 'rails', q: null, sort: null })
    })

    it('絞り込んでいるとき、絞り込んでいるタグと、「タグを外す」のリンクを表示する', async () => {
      const wrapper = await mountView({ tag: 'rails' })

      expect(wrapper.text()).toContain('タグで絞り込み中:rails')
      expect(linkByText(wrapper, 'タグを外す')?.props('to')).toEqual({ path: '/', query: {} })
    })

    // active-tag は、main.css で黄色にするクラス
    it('絞り込んでいるとき、記事のタグのうち、絞り込んでいるタグだけに active-tag を付ける', async () => {
      respond([{ ...articles[0]!, tag_names: ['rails', 'vue'] }])

      const wrapper = await mountView({ tag: 'rails' })

      expect(linkByText(wrapper, 'rails')?.classes()).toContain('active-tag')
      expect(linkByText(wrapper, 'vue')?.classes()).not.toContain('active-tag')
    })

    it('絞り込んでいないとき、「タグを外す」のリンクを表示しない', async () => {
      const wrapper = await mountView()

      expect(wrapper.text()).not.toContain('タグで絞り込み中:')
      expect(linkByText(wrapper, 'タグを外す')).toBeUndefined()
    })

    it('絞り込んでいるとき、「前へ」「次へ」は、タグを保ったまま前後のページに移る', async () => {
      respond(articles, { page: 2, total_pages: 3 })

      const wrapper = await mountView({ page: 2, tag: 'rails' })

      expect(linkByText(wrapper, '前へ')?.props('to')).toEqual({
        path: '/',
        query: { page: 1, tag: 'rails' },
      })
      expect(linkByText(wrapper, '次へ')?.props('to')).toEqual({
        path: '/',
        query: { page: 3, tag: 'rails' },
      })
    })

    // タグを押して / から /?tag=vue に移るとき、router は画面を作り直さず、props の tag だけを変える。setProps でそれを再現する
    it('表示中に絞り込むタグが変わったとき、そのタグの記事を取り直して表示する', async () => {
      const wrapper = await mountView({ tag: 'rails' })
      const vueArticles = [{ ...articles[1]!, id: 3, title: 'vue の記事' }]
      respond(vueArticles)

      await wrapper.setProps({ tag: 'vue' })
      await flushPromises()

      expect(fetchArticles).toHaveBeenLastCalledWith({ page: 1, tag: 'vue', q: null, sort: null })
      const items = wrapper.findAll('article')
      expect(items).toHaveLength(1)
      expect(items[0]!.text()).toContain('vue の記事')
      expect(wrapper.text()).toContain('タグで絞り込み中:vue')
    })

    it('絞り込んでいて、そのタグの記事が1件もない場合、「条件に合う記事はありません」と表示する', async () => {
      respond([], { total_count: 0, total_pages: 0 })

      const wrapper = await mountView({ tag: 'rails' })

      expect(wrapper.text()).toContain('条件に合う記事はありません')
      expect(wrapper.text()).not.toContain('記事はまだありません')
    })

    it('絞り込んでいて、開いたページに記事がない場合、そのタグの1ページ目へのリンクを表示する', async () => {
      respond([], { page: 5, total_count: 21, total_pages: 2 })

      const wrapper = await mountView({ page: 5, tag: 'rails' })

      expect(wrapper.text()).toContain('このページには記事がありません')
      expect(linkByText(wrapper, '1ページ目へ')?.props('to')).toEqual({
        path: '/',
        query: { tag: 'rails' },
      })
    })
  })

  describe('キーワード', () => {
    // 検索の欄に value を入れて、送る(「検索」ボタンを押す、または Enter キーを押す)
    async function search(wrapper: VueWrapper, value: string) {
      await wrapper.find('input[type="search"]').setValue(value)
      await wrapper.find('form').trigger('submit')
    }

    it('検索の欄と「検索」ボタンを表示する。絞り込んでいないとき、欄は空にする', async () => {
      const wrapper = await mountView()

      expect(wrapper.find<HTMLInputElement>('input[type="search"]').element.value).toBe('')
      expect(wrapper.find('form button').text()).toBe('検索')
    })

    it('受け取ったキーワードで記事の一覧を取り、検索の欄にキーワードを入れておく', async () => {
      const wrapper = await mountView({ q: 'N+1' })

      expect(fetchArticles).toHaveBeenCalledWith({ page: 1, tag: null, q: 'N+1', sort: null })
      expect(wrapper.find<HTMLInputElement>('input[type="search"]').element.value).toBe('N+1')
    })

    it('欄に語を入れて送ったとき、キーワードで絞り込んだ一覧の1ページ目に移る', async () => {
      const wrapper = await mountView({ page: 3 })

      await search(wrapper, 'N+1')

      expect(push).toHaveBeenCalledWith({ path: '/', query: { q: 'N+1' } })
    })

    it('タグで絞り込んでいるときに送ったとき、タグを保ち、前後の空白を取ったキーワードで移る', async () => {
      const wrapper = await mountView({ tag: 'rails' })

      await search(wrapper, '　N+1 ')

      expect(push).toHaveBeenCalledWith({ path: '/', query: { tag: 'rails', q: 'N+1' } })
    })

    it('欄が空白だけで送ったとき、キーワードを外し、タグを保った一覧に移る', async () => {
      const wrapper = await mountView({ tag: 'rails', q: 'N+1' })

      await search(wrapper, ' 　')

      expect(push).toHaveBeenCalledWith({ path: '/', query: { tag: 'rails' } })
    })

    it('キーワードで絞り込んでいるとき、キーワードと、キーワードだけを外す「検索を外す」のリンクを表示する', async () => {
      const wrapper = await mountView({ tag: 'rails', q: 'N+1' })

      expect(wrapper.text()).toContain('検索:N+1')
      expect(linkByText(wrapper, '検索を外す')?.props('to')).toEqual({ path: '/', query: { tag: 'rails' } })
    })

    it('キーワードで絞り込んでいないとき、「検索を外す」のリンクを表示しない', async () => {
      const wrapper = await mountView()

      expect(wrapper.text()).not.toContain('検索:')
      expect(linkByText(wrapper, '検索を外す')).toBeUndefined()
    })

    it('タグとキーワードで絞り込んでいるとき、「タグを外す」は、キーワードを保つ', async () => {
      const wrapper = await mountView({ tag: 'rails', q: 'N+1' })

      expect(linkByText(wrapper, 'タグを外す')?.props('to')).toEqual({ path: '/', query: { q: 'N+1' } })
    })

    it('キーワードで絞り込んでいて、記事が1件もない場合、「条件に合う記事はありません」と表示する', async () => {
      respond([], { total_count: 0, total_pages: 0 })

      const wrapper = await mountView({ q: 'N+1' })

      expect(wrapper.text()).toContain('条件に合う記事はありません')
      expect(wrapper.text()).not.toContain('記事はまだありません')
    })

    it('「前へ」「次へ」は、タグとキーワードを保ったまま前後のページに移る', async () => {
      respond(articles, { page: 2, total_pages: 3 })

      const wrapper = await mountView({ page: 2, tag: 'rails', q: 'N+1' })

      expect(linkByText(wrapper, '前へ')?.props('to')).toEqual({
        path: '/',
        query: { page: 1, tag: 'rails', q: 'N+1' },
      })
      expect(linkByText(wrapper, '次へ')?.props('to')).toEqual({
        path: '/',
        query: { page: 3, tag: 'rails', q: 'N+1' },
      })
    })

    it('開いたページに記事がない場合、「1ページ目へ」は、タグとキーワードを保つ', async () => {
      respond([], { page: 5, total_count: 21, total_pages: 2 })

      const wrapper = await mountView({ page: 5, tag: 'rails', q: 'N+1' })

      expect(linkByText(wrapper, '1ページ目へ')?.props('to')).toEqual({
        path: '/',
        query: { tag: 'rails', q: 'N+1' },
      })
    })

    // 検索したときやブラウザの「戻る」で /?q=N%2B1 から /?q=Vue に移るとき、router は画面を作り直さず、props の q だけを変える
    it('表示中にキーワードが変わったとき、そのキーワードの記事を取り直し、欄の値も入れ直す', async () => {
      const wrapper = await mountView({ q: 'N+1' })
      const vueArticles = [{ ...articles[1]!, id: 3, title: 'Vue の記事' }]
      respond(vueArticles)

      await wrapper.setProps({ q: 'Vue' })
      await flushPromises()

      expect(fetchArticles).toHaveBeenLastCalledWith({ page: 1, tag: null, q: 'Vue', sort: null })
      expect(wrapper.findAll('article')).toHaveLength(1)
      expect(wrapper.find<HTMLInputElement>('input[type="search"]').element.value).toBe('Vue')
    })
  })

  describe('並び順', () => {
    it('新しい順のとき、「新しい順」は文字だけにし、「古い順」を、タグとキーワードを保った古い順の1ページ目へのリンクにする', async () => {
      respond(articles, { page: 2, total_pages: 3 })

      const wrapper = await mountView({ page: 2, tag: 'rails', q: 'N+1' })

      expect(wrapper.find('.sort').text()).toContain('新しい順')
      expect(linkByText(wrapper, '新しい順')).toBeUndefined()
      expect(linkByText(wrapper, '古い順')?.props('to')).toEqual({
        path: '/',
        query: { tag: 'rails', q: 'N+1', sort: 'asc' },
      })
    })

    it('古い順のとき、「古い順」は文字だけにし、「新しい順」を、タグとキーワードを保った新しい順の1ページ目へのリンクにする', async () => {
      respond(articles, { page: 2, total_pages: 3 })

      const wrapper = await mountView({ page: 2, tag: 'rails', q: 'N+1', sort: 'asc' })

      expect(wrapper.find('.sort').text()).toContain('古い順')
      expect(linkByText(wrapper, '古い順')).toBeUndefined()
      expect(linkByText(wrapper, '新しい順')?.props('to')).toEqual({
        path: '/',
        query: { tag: 'rails', q: 'N+1' },
      })
    })

    it('受け取った並び順で、記事の一覧を取る', async () => {
      await mountView({ sort: 'asc' })

      expect(fetchArticles).toHaveBeenCalledWith({ page: 1, tag: null, q: null, sort: 'asc' })
    })

    it('古い順のときに検索したとき、並び順を保って移る', async () => {
      const wrapper = await mountView({ sort: 'asc' })

      await wrapper.find('input[type="search"]').setValue('N+1')
      await wrapper.find('form').trigger('submit')

      expect(push).toHaveBeenCalledWith({ path: '/', query: { q: 'N+1', sort: 'asc' } })
    })

    it('記事が1件もない場合、並び順の切り替えを表示しない', async () => {
      respond([], { total_count: 0, total_pages: 0 })

      const wrapper = await mountView()

      expect(wrapper.find('.sort').exists()).toBe(false)
    })

    it('古い順のとき、「前へ」「次へ」「タグを外す」「検索を外す」と記事のタグのリンクは、並び順を保つ', async () => {
      respond([{ ...articles[0]!, tag_names: ['vue'] }], { page: 2, total_pages: 3 })

      const wrapper = await mountView({ page: 2, tag: 'rails', q: 'N+1', sort: 'asc' })

      const to = (text: string) => linkByText(wrapper, text)?.props('to')
      expect(to('前へ')).toEqual({ path: '/', query: { page: 1, tag: 'rails', q: 'N+1', sort: 'asc' } })
      expect(to('次へ')).toEqual({ path: '/', query: { page: 3, tag: 'rails', q: 'N+1', sort: 'asc' } })
      expect(to('タグを外す')).toEqual({ path: '/', query: { q: 'N+1', sort: 'asc' } })
      expect(to('検索を外す')).toEqual({ path: '/', query: { tag: 'rails', sort: 'asc' } })
      expect(to('vue')).toEqual({ path: '/', query: { tag: 'vue', sort: 'asc' } })
    })

    it('古い順で、開いたページに記事がない場合、「1ページ目へ」は、並び順を保つ', async () => {
      respond([], { page: 5, total_count: 21, total_pages: 2 })

      const wrapper = await mountView({ page: 5, sort: 'asc' })

      expect(linkByText(wrapper, '1ページ目へ')?.props('to')).toEqual({ path: '/', query: { sort: 'asc' } })
    })

    // 「古い順」を押して / から /?sort=asc に移るとき、router は画面を作り直さず、props の sort だけを変える
    it('表示中に並び順が変わったとき、その並び順の記事を取り直して表示する', async () => {
      const wrapper = await mountView()
      respond([articles[1]!, articles[0]!])

      await wrapper.setProps({ sort: 'asc' })
      await flushPromises()

      expect(fetchArticles).toHaveBeenLastCalledWith({ page: 1, tag: null, q: null, sort: 'asc' })
      expect(wrapper.findAll('article')[0]!.text()).toContain('古い記事')
    })
  })

  it('記事の一覧を取れなかった場合、エラーを表示する', async () => {
    vi.mocked(fetchArticles).mockRejectedValue(new Error('500'))

    const wrapper = await mountView()

    expect(wrapper.find('[role="alert"]').text()).toBe('記事を取得できませんでした')
  })

  it('ログインしている間、「記事を書く」のリンクを表示する', async () => {
    const wrapper = await mountView()

    await notifyAuthState(member)

    expect(newArticleLink(wrapper)?.text()).toBe('記事を書く')
  })

  it('未ログインの間、「記事を書く」のリンクを表示しない', async () => {
    const wrapper = await mountView()

    await notifyAuthState(null)

    expect(newArticleLink(wrapper)).toBeUndefined()
  })
})
