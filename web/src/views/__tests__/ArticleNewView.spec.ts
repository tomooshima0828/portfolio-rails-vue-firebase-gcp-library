import { describe, it, expect, vi, beforeEach } from 'vitest'
import { config, flushPromises, mount, RouterLinkStub, type VueWrapper } from '@vue/test-utils'

import { createArticle } from '@/api/articles'
import ArticleNewView from '../ArticleNewView.vue'

// 記事の API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは articles.spec.ts で確かめている
vi.mock('@/api/articles', () => ({ createArticle: vi.fn() }))

// 画面を移す頼み(router.push)を受け取る偽物。どこへ移ろうとしたかだけを見る
// vi.mock は import より先に動くので、偽物は vi.hoisted で先に作っておく
const push = vi.hoisted(() => vi.fn())
vi.mock('vue-router', () => ({ useRouter: () => ({ push }) }))

// RouterLink は、本物の router なしで描けるように、行き先(to)だけを持つ偽物にする
config.global.stubs = { RouterLink: RouterLinkStub }

const article = {
  id: 1,
  title: 'タイトル',
  body: '本文',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
  tag_names: [],
  bookmarks_count: 0,
}

// タイトルと本文とタグの欄を入れて、フォームを送る
async function submit(wrapper: VueWrapper, title = 'タイトル', body = '本文', tags = '') {
  await wrapper.find('input[name="title"]').setValue(title)
  await wrapper.find('textarea[name="body"]').setValue(body)
  await wrapper.find('input[name="tags"]').setValue(tags)
  await wrapper.find('form').trigger('submit')
  // createArticle の結果を待つ
  await flushPromises()
}

describe('ArticleNewView', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(createArticle).mockResolvedValue({ ok: true, article })
  })

  it('タイトルと本文は空では送れず、タイトルは100文字までしか入らない', () => {
    const wrapper = mount(ArticleNewView)

    const title = wrapper.find('input[name="title"]')
    expect(title.attributes('required')).toBeDefined()
    expect(title.attributes('maxlength')).toBe('100')
    expect(wrapper.find('textarea[name="body"]').attributes('required')).toBeDefined()
  })

  it('一覧画面への「キャンセル」リンクを表示する', () => {
    const wrapper = mount(ArticleNewView)

    const cancel = wrapper.findComponent(RouterLinkStub)
    expect(cancel.exists() && cancel.text()).toBe('キャンセル')
    expect(cancel.props('to')).toBe('/')
  })

  it('記事が保存されたとき、一覧画面に移る', async () => {
    const wrapper = mount(ArticleNewView)

    await submit(wrapper, 'タイトル', '本文')

    expect(createArticle).toHaveBeenCalledWith({ title: 'タイトル', body: '本文', tag_names: [] })
    expect(push).toHaveBeenCalledWith('/')
  })

  // 小文字にそろえることは Rails が行うので、画面は入れたままの大文字で送る
  it('タグの欄の入力を区切って、タグの名前として記事と一緒に送る', async () => {
    const wrapper = mount(ArticleNewView)

    await submit(wrapper, 'タイトル', '本文', 'Rails, vue、テスト')

    expect(createArticle).toHaveBeenCalledWith({
      title: 'タイトル',
      body: '本文',
      tag_names: ['Rails', 'vue', 'テスト'],
    })
  })

  it('送ってから応答が返るまで、送るボタンを押せない', async () => {
    // 返事が来ないままの createArticle にして、応答を待っている状態を作る
    vi.mocked(createArticle).mockReturnValue(new Promise(() => {}))
    const wrapper = mount(ArticleNewView)
    const button = wrapper.find('button[type="submit"]')
    expect(button.attributes('disabled')).toBeUndefined()

    await submit(wrapper)

    expect(button.attributes('disabled')).toBeDefined()
  })

  it('422 の場合、項目ごとのエラーを表示し、投稿画面に留まる', async () => {
    vi.mocked(createArticle).mockResolvedValue({
      ok: false,
      errors: { title: ["can't be blank"], body: ["can't be blank"] },
    })
    const wrapper = mount(ArticleNewView)

    await submit(wrapper)

    expect(wrapper.text()).toContain("タイトル:can't be blank")
    expect(wrapper.text()).toContain("本文:can't be blank")
    expect(push).not.toHaveBeenCalled()
  })

  it('タグのエラーで 422 が返った場合、「タグ:」で始まるエラーを表示する', async () => {
    vi.mocked(createArticle).mockResolvedValue({
      ok: false,
      errors: { tag_names: ['must be 5 or fewer'] },
    })
    const wrapper = mount(ArticleNewView)

    await submit(wrapper)

    expect(wrapper.text()).toContain('タグ:must be 5 or fewer')
  })

  it('記事を保存できなかった場合、エラーを表示し、投稿画面に留まる', async () => {
    vi.mocked(createArticle).mockRejectedValue(new Error('401'))
    const wrapper = mount(ArticleNewView)

    await submit(wrapper)

    expect(wrapper.find('[role="alert"]').text()).toBe('投稿できませんでした')
    expect(push).not.toHaveBeenCalled()
  })
})
