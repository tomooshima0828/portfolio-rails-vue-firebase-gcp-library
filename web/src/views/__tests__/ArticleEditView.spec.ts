import { describe, it, expect, vi, beforeEach } from 'vitest'
import { flushPromises, mount, type VueWrapper } from '@vue/test-utils'

import { fetchArticle, updateArticle, type Article } from '@/api/articles'
import { fetchMe } from '@/api/me'
import ArticleEditView from '../ArticleEditView.vue'

// 記事の API と、会員の API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは articles.spec.ts と me.spec.ts で確かめている
// 編集画面はガードでログインしている会員しか開けないので、詳細画面のテストと違い、Firebase の SDK とストアは使わない
vi.mock('@/api/articles', () => ({ fetchArticle: vi.fn(), updateArticle: vi.fn() }))
vi.mock('@/api/me', () => ({ fetchMe: vi.fn() }))

// 画面を移す頼み(router.push)を受け取る偽物。どこへ移ろうとしたかだけを見る(ArticleNewView.spec.ts と同じ)
// vi.mock は import より先に動くので、偽物は vi.hoisted で先に作っておく
const push = vi.hoisted(() => vi.fn())
vi.mock('vue-router', () => ({ useRouter: () => ({ push }) }))

// member_id が 1 の記事
const article: Article = {
  id: 1,
  title: '今のタイトル',
  body: '今の本文',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
  tag_names: [],
  bookmarks_count: 0,
}

// タグが2つ付いた記事
const taggedArticle: Article = { ...article, tag_names: ['rails', 'vue'] }

// GET /api/me が返す会員。me は記事を書いた会員、otherMe は他人
const me = { id: 1, firebase_uid: 'uid-1' }
const otherMe = { id: 2, firebase_uid: 'uid-2' }

// router は、URL の :id を props の id として渡す(router の props: true)。テストでは、それを直接渡す
async function mountView(id = '1') {
  const wrapper = mount(ArticleEditView, { props: { id } })
  // fetchArticle と fetchMe の結果を待つ
  await flushPromises()
  return wrapper
}

// タイトルと本文を入れて、フォームを送る。tags を渡したときは、タグの欄も書き換える
async function submit(
  wrapper: VueWrapper,
  title = '新しいタイトル',
  body = '新しい本文',
  tags?: string,
) {
  await wrapper.find('input[name="title"]').setValue(title)
  await wrapper.find('textarea[name="body"]').setValue(body)
  if (tags !== undefined) await wrapper.find('input[name="tags"]').setValue(tags)
  await wrapper.find('form').trigger('submit')
  // updateArticle の結果を待つ
  await flushPromises()
}

describe('ArticleEditView', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(fetchArticle).mockResolvedValue(article)
    vi.mocked(fetchMe).mockResolvedValue(me)
    vi.mocked(updateArticle).mockResolvedValue({ ok: true, article })
  })

  describe('開いたとき', () => {
    it('自分の記事なら、今のタイトルと本文を入れたフォームを表示する', async () => {
      const wrapper = await mountView('1')

      expect(fetchArticle).toHaveBeenCalledWith('1')
      expect(fetchMe).toHaveBeenCalled()
      expect((wrapper.find('input[name="title"]').element as HTMLInputElement).value).toBe('今のタイトル')
      expect((wrapper.find('textarea[name="body"]').element as HTMLTextAreaElement).value).toBe('今の本文')
    })

    it('記事の今のタグを、「, 」でつないでタグの欄に入れる', async () => {
      vi.mocked(fetchArticle).mockResolvedValue(taggedArticle)

      const wrapper = await mountView()

      expect((wrapper.find('input[name="tags"]').element as HTMLInputElement).value).toBe('rails, vue')
    })

    it('タイトルと本文は空では送れず、タイトルは100文字までしか入らない(投稿画面と同じ)', async () => {
      const wrapper = await mountView()

      const title = wrapper.find('input[name="title"]')
      expect(title.attributes('required')).toBeDefined()
      expect(title.attributes('maxlength')).toBe('100')
      expect(wrapper.find('textarea[name="body"]').attributes('required')).toBeDefined()
    })

    it('記事がない場合、「記事が見つかりません」と表示し、フォームを表示しない', async () => {
      vi.mocked(fetchArticle).mockResolvedValue(null)

      const wrapper = await mountView()

      expect(wrapper.text()).toContain('記事が見つかりません')
      expect(wrapper.find('form').exists()).toBe(false)
    })

    it('他人の記事の場合、「この記事は編集できません」と表示し、フォームを表示しない', async () => {
      vi.mocked(fetchMe).mockResolvedValue(otherMe)

      const wrapper = await mountView()

      expect(wrapper.text()).toContain('この記事は編集できません')
      expect(wrapper.find('form').exists()).toBe(false)
    })

    it('記事を取れなかった場合、エラーを表示し、フォームを表示しない', async () => {
      vi.mocked(fetchArticle).mockRejectedValue(new Error('500'))

      const wrapper = await mountView()

      expect(wrapper.find('[role="alert"]').text()).toBe('記事を取得できませんでした')
      expect(wrapper.find('form').exists()).toBe(false)
    })

    it('ログインしている会員を取れなかった場合、エラーを表示し、フォームを表示しない', async () => {
      vi.mocked(fetchMe).mockRejectedValue(new Error('401'))

      const wrapper = await mountView()

      expect(wrapper.find('[role="alert"]').text()).toBe('記事を取得できませんでした')
      expect(wrapper.find('form').exists()).toBe(false)
    })
  })

  describe('保存したとき', () => {
    it('記事が更新されたとき、その記事の詳細画面に移る', async () => {
      const wrapper = await mountView('1')

      await submit(wrapper, '新しいタイトル', '新しい本文')

      expect(updateArticle).toHaveBeenCalledWith('1', {
        title: '新しいタイトル',
        body: '新しい本文',
        tag_names: [],
      })
      expect(push).toHaveBeenCalledWith('/articles/1')
    })

    it('タグの欄を書き換えた場合、欄の入力を区切ったタグの名前を送る', async () => {
      vi.mocked(fetchArticle).mockResolvedValue(taggedArticle)
      const wrapper = await mountView()

      await submit(wrapper, '新しいタイトル', '新しい本文', 'peach, vue')

      expect(updateArticle).toHaveBeenCalledWith('1', {
        title: '新しいタイトル',
        body: '新しい本文',
        tag_names: ['peach', 'vue'],
      })
    })

    // タイトルを直しただけで、タグが外れてしまう誤りを防ぐ
    it('タグの欄を書き換えずに保存した場合、今のタグをそのまま送る', async () => {
      vi.mocked(fetchArticle).mockResolvedValue(taggedArticle)
      const wrapper = await mountView()

      await submit(wrapper, '新しいタイトル', '新しい本文')

      expect(updateArticle).toHaveBeenCalledWith('1', {
        title: '新しいタイトル',
        body: '新しい本文',
        tag_names: ['rails', 'vue'],
      })
    })

    it('送ってから応答が返るまで、保存のボタンを押せない(投稿画面と同じ)', async () => {
      // 返事が来ないままの updateArticle にして、応答を待っている状態を作る
      vi.mocked(updateArticle).mockReturnValue(new Promise(() => {}))
      const wrapper = await mountView()
      const button = wrapper.find('button[type="submit"]')
      expect(button.attributes('disabled')).toBeUndefined()

      await submit(wrapper)

      expect(button.attributes('disabled')).toBeDefined()
    })

    it('422 の場合、項目ごとのエラーを表示し、編集画面に留まる', async () => {
      vi.mocked(updateArticle).mockResolvedValue({
        ok: false,
        errors: { title: ["can't be blank"], body: ["can't be blank"] },
      })
      const wrapper = await mountView()

      await submit(wrapper)

      expect(wrapper.text()).toContain("タイトル:can't be blank")
      expect(wrapper.text()).toContain("本文:can't be blank")
      expect(push).not.toHaveBeenCalled()
    })

    it('タグのエラーで 422 が返った場合、「タグ:」で始まるエラーを表示する', async () => {
      vi.mocked(updateArticle).mockResolvedValue({
        ok: false,
        errors: { tag_names: ['must be 5 or fewer'] },
      })
      const wrapper = await mountView()

      await submit(wrapper)

      expect(wrapper.text()).toContain('タグ:must be 5 or fewer')
    })

    it('422 以外で保存できなかった場合、「保存できませんでした」と表示し、編集画面に留まる', async () => {
      vi.mocked(updateArticle).mockRejectedValue(new Error('500'))
      const wrapper = await mountView()

      await submit(wrapper)

      expect(wrapper.find('[role="alert"]').text()).toBe('保存できませんでした')
      expect(push).not.toHaveBeenCalled()
    })
  })
})
