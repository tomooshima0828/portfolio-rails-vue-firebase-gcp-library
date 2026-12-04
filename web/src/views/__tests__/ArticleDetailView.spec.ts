import { describe, it, expect, vi, beforeEach } from 'vitest'
import { flushPromises, mount, RouterLinkStub } from '@vue/test-utils'

import { fetchArticle, type Article } from '@/api/articles'
import ArticleDetailView from '../ArticleDetailView.vue'

// 記事の API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは articles.spec.ts で確かめている
vi.mock('@/api/articles', () => ({ fetchArticle: vi.fn() }))

const article: Article = {
  id: 1,
  title: 'タイトル',
  body: '本文',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
}

// router は、URL の :id を props の id として渡す(router の props: true)。テストでは、それを直接渡す
// RouterLink は、本物の router なしで描けるように、行き先(to)だけを持つ偽物にする
async function mountView(id = '1') {
  const wrapper = mount(ArticleDetailView, {
    props: { id },
    global: { stubs: { RouterLink: RouterLinkStub } },
  })
  // fetchArticle の結果を待つ
  await flushPromises()
  return wrapper
}

describe('ArticleDetailView', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(fetchArticle).mockResolvedValue(article)
  })

  it('記事のタイトル、本文、投稿日時と、一覧画面へのリンクを表示する', async () => {
    const wrapper = await mountView('1')

    expect(fetchArticle).toHaveBeenCalledWith('1')
    expect(wrapper.find('h1').text()).toBe('タイトル')
    expect(wrapper.text()).toContain('本文')
    // Rails は UTC で返す。画面は日本時間で出す
    expect(wrapper.text()).toContain('2026/11/7 19:00:00')
    const link = wrapper.findComponent(RouterLinkStub)
    expect(link.text()).toBe('一覧に戻る')
    expect(link.props('to')).toBe('/')
  })

  it('記事がない場合、「記事が見つかりません」と表示する', async () => {
    vi.mocked(fetchArticle).mockResolvedValue(null)

    const wrapper = await mountView()

    expect(wrapper.text()).toContain('記事が見つかりません')
  })

  it('記事を取れなかった場合、エラーを表示する', async () => {
    vi.mocked(fetchArticle).mockRejectedValue(new Error('500'))

    const wrapper = await mountView()

    expect(wrapper.find('[role="alert"]').text()).toBe('記事を取得できませんでした')
  })
})
