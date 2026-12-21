import { describe, it, expect, vi, beforeEach } from 'vitest'
import { flushPromises, mount, RouterLinkStub, type VueWrapper } from '@vue/test-utils'

import type { ArticleSummary, PageMeta } from '@/api/articles'
import { fetchBookmarks } from '@/api/bookmarks'
import BookmarkListView from '../BookmarkListView.vue'

// ブックマークの API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは bookmarks.spec.ts で確かめている
vi.mock('@/api/bookmarks', () => ({ fetchBookmarks: vi.fn() }))

// API が返す順(ブックマークした新しい順)の記事
const articles: ArticleSummary[] = [
  {
    id: 2,
    title: '新しくブックマークした記事',
    excerpt: '新しくブックマークした記事の抜粋',
    member_id: 1,
    created_at: '2026-11-07T10:00:00.000Z',
    updated_at: '2026-11-07T10:00:00.000Z',
    tag_names: ['rails', 'vue'],
    bookmarks_count: 3,
  },
  {
    id: 1,
    title: '前にブックマークした記事',
    excerpt: '前にブックマークした記事の抜粋',
    member_id: 1,
    created_at: '2026-11-06T10:00:00.000Z',
    updated_at: '2026-11-06T10:00:00.000Z',
    tag_names: [],
    bookmarks_count: 1,
  },
]

// 偽物の fetchBookmarks が、記事 items と、ページの情報を返すようにする(ArticleListView.spec.ts と同じ)。
// ページの情報は、指定しなかった項目を「全1ページの1ページ目」にする
function respond(items: ArticleSummary[], meta: Partial<PageMeta> = {}) {
  vi.mocked(fetchBookmarks).mockResolvedValue({
    articles: items,
    meta: { page: 1, per_page: 20, total_count: items.length, total_pages: 1, ...meta },
  })
}

// ページ番号は、本物の画面では router が URL の ?page= から渡す。ここでは props で直接渡す。
// RouterLink は、本物の router なしで描けるように、行き先(to)だけを持つ偽物にする
async function mountView(page = 1) {
  const wrapper = mount(BookmarkListView, {
    props: { page },
    global: { stubs: { RouterLink: RouterLinkStub } },
  })
  // fetchBookmarks の結果を待つ
  await flushPromises()
  return wrapper
}

// 表示の文字で、リンクを探す。「前へ」「次へ」など
function linkByText(wrapper: VueWrapper, text: string) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.text() === text)
}

describe('BookmarkListView', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    respond(articles)
  })

  it('記事のタイトル、抜粋、投稿日時、ブックマークの数を、API が返した順に表示する', async () => {
    const wrapper = await mountView()

    const items = wrapper.findAll('article')
    expect(items).toHaveLength(2)
    expect(items[0]!.text()).toContain('新しくブックマークした記事')
    expect(items[0]!.text()).toContain('新しくブックマークした記事の抜粋')
    // Rails は UTC で返す。画面は日本時間で出す
    expect(items[0]!.text()).toContain('2026/11/7 19:00:00')
    expect(items[0]!.text()).toContain('ブックマーク 3')
    expect(items[1]!.text()).toContain('前にブックマークした記事')
    expect(items[1]!.text()).toContain('ブックマーク 1')
  })

  it('記事のタイトルを、その記事の詳細画面へのリンクにする', async () => {
    const wrapper = await mountView()

    const items = wrapper.findAll('article')
    const firstLink = items[0]!.findComponent(RouterLinkStub)
    expect(firstLink.text()).toBe('新しくブックマークした記事')
    expect(firstLink.props('to')).toBe('/articles/2')
  })

  it('記事のタグを、そのタグで絞り込んだ一覧画面へのリンクとして表示する', async () => {
    const wrapper = await mountView()

    const links = wrapper.findAllComponents(RouterLinkStub)
    expect(links.find((link) => link.text() === 'rails')?.props('to')).toEqual({
      path: '/',
      query: { tag: 'rails' },
    })
    expect(links.find((link) => link.text() === 'vue')?.props('to')).toEqual({
      path: '/',
      query: { tag: 'vue' },
    })
  })

  it('受け取ったページ番号で、ブックマークの一覧を取る', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    await mountView(2)

    expect(fetchBookmarks).toHaveBeenCalledWith({ page: 2 })
  })

  it('今のページと全ページ数を表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    const wrapper = await mountView(2)

    expect(wrapper.text()).toContain('2 / 3 ページ')
  })

  it('2ページ目以降では、前のページへの「前へ」のリンクを表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    const wrapper = await mountView(2)

    expect(linkByText(wrapper, '前へ')?.props('to')).toEqual({ path: '/bookmarks', query: { page: 1 } })
  })

  it('1ページ目では、「前へ」のリンクを表示しない', async () => {
    respond(articles, { page: 1, total_pages: 3 })

    const wrapper = await mountView(1)

    expect(linkByText(wrapper, '前へ')).toBeUndefined()
  })

  it('最後のページより前では、次のページへの「次へ」のリンクを表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })

    const wrapper = await mountView(2)

    expect(linkByText(wrapper, '次へ')?.props('to')).toEqual({ path: '/bookmarks', query: { page: 3 } })
  })

  it('最後のページでは、「次へ」のリンクを表示しない', async () => {
    respond(articles, { page: 3, total_pages: 3 })

    const wrapper = await mountView(3)

    expect(linkByText(wrapper, '次へ')).toBeUndefined()
  })

  // 「次へ」で /bookmarks から /bookmarks?page=2 に移るとき、router は画面を作り直さず、props の page だけを変える。setProps でそれを再現する
  it('表示中にページ番号が変わったとき、そのページの記事を取り直して表示する', async () => {
    respond(articles, { page: 2, total_pages: 3 })
    const wrapper = await mountView(2)
    const thirdPage = [{ ...articles[1]!, id: 3, title: '3ページ目の記事' }]
    respond(thirdPage, { page: 3, total_pages: 3 })

    await wrapper.setProps({ page: 3 })
    await flushPromises()

    expect(fetchBookmarks).toHaveBeenLastCalledWith({ page: 3 })
    const items = wrapper.findAll('article')
    expect(items).toHaveLength(1)
    expect(items[0]!.text()).toContain('3ページ目の記事')
    expect(wrapper.text()).toContain('3 / 3 ページ')
  })

  it('ブックマークが1件もない場合、「ブックマークした記事はまだありません」と表示し、ページの表示と「前へ」「次へ」を表示しない', async () => {
    respond([], { total_count: 0, total_pages: 0 })

    const wrapper = await mountView()

    expect(wrapper.findAll('article')).toHaveLength(0)
    expect(wrapper.text()).toContain('ブックマークした記事はまだありません')
    // ページの表示と「前へ」「次へ」は、nav の中にまとめて置く
    expect(wrapper.find('nav').exists()).toBe(false)
  })

  it('ブックマークはあるが、開いたページに記事がない場合、「このページには記事がありません」と、1ページ目へのリンクを表示する', async () => {
    respond([], { page: 5, total_count: 21, total_pages: 2 })

    const wrapper = await mountView(5)

    expect(wrapper.text()).toContain('このページには記事がありません')
    expect(linkByText(wrapper, '1ページ目へ')?.props('to')).toEqual({ path: '/bookmarks', query: {} })
    expect(wrapper.find('nav').exists()).toBe(false)
  })

  it('ブックマークの一覧を取れなかった場合、「ブックマークを取得できませんでした」と表示する', async () => {
    vi.mocked(fetchBookmarks).mockRejectedValue(new Error('500'))

    const wrapper = await mountView()

    expect(wrapper.find('[role="alert"]').text()).toBe('ブックマークを取得できませんでした')
  })

  it('一覧を取れたかどうかにかかわらず、一覧画面への「一覧に戻る」リンクを表示する', async () => {
    const loaded = await mountView()
    expect(linkByText(loaded, '一覧に戻る')?.props('to')).toBe('/')

    vi.mocked(fetchBookmarks).mockRejectedValue(new Error('500'))
    const failed = await mountView()
    expect(linkByText(failed, '一覧に戻る')?.props('to')).toBe('/')
  })
})
