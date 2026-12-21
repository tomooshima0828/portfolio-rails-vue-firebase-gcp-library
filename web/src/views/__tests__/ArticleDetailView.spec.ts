import { describe, it, expect, vi, beforeEach } from 'vitest'
import { flushPromises, mount, RouterLinkStub, type VueWrapper } from '@vue/test-utils'
import { createPinia } from 'pinia'
import type { User } from 'firebase/auth'

import { deleteArticle, fetchArticle, type Article } from '@/api/articles'
import { createBookmark, deleteBookmark, fetchBookmarked } from '@/api/bookmarks'
import { fetchMe } from '@/api/me'
import ArticleDetailView from '../ArticleDetailView.vue'

// Firebase の SDK を偽物に差し替える。ストアがログイン状態を受け取る入口(ArticleListView.spec.ts と同じ)
// vi.mock は import より先に動くので、偽物は vi.hoisted で先に作っておく
const firebaseAuth = vi.hoisted(() => ({
  onAuthStateChanged: vi.fn(),
  signInWithPopup: vi.fn(),
  signOut: vi.fn(),
  GoogleAuthProvider: class {},
}))
vi.mock('firebase/auth', () => firebaseAuth)
vi.mock('@/firebase', () => ({ auth: { name: 'fake-auth' } }))

// 記事の API と、会員の API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは articles.spec.ts と me.spec.ts で確かめている
vi.mock('@/api/articles', () => ({ fetchArticle: vi.fn(), deleteArticle: vi.fn() }))
vi.mock('@/api/me', () => ({ fetchMe: vi.fn() }))
// ブックマークの API を呼ぶ関数を偽物に差し替える。Rails とのやりとりは bookmarks.spec.ts で確かめている
vi.mock('@/api/bookmarks', () => ({
  fetchBookmarked: vi.fn(),
  createBookmark: vi.fn(),
  deleteBookmark: vi.fn(),
}))

// 画面を移す頼み(router.push)を受け取る偽物。どこへ移ろうとしたかだけを見る(ArticleNewView.spec.ts と同じ)
const push = vi.hoisted(() => vi.fn())
vi.mock('vue-router', () => ({ useRouter: () => ({ push }) }))

// member_id が 1 の記事
const article: Article = {
  id: 1,
  title: 'タイトル',
  body: '本文',
  member_id: 1,
  created_at: '2026-11-07T10:00:00.000Z',
  updated_at: '2026-11-07T10:00:00.000Z',
  tag_names: [],
  bookmarks_count: 0,
}

// ログインしている会員。Firebase の SDK が渡すもの(uid)と、GET /api/me が返すもの(id)
const member = { uid: 'uid-1' } as User
const me = { id: 1, firebase_uid: 'uid-1' }
const otherMe = { id: 2, firebase_uid: 'uid-2' }

// router は、URL の :id を props の id として渡す(router の props: true)。テストでは、それを直接渡す
// RouterLink は、本物の router なしで描けるように、行き先(to)だけを持つ偽物にする
async function mountView(id = '1') {
  const wrapper = mount(ArticleDetailView, {
    props: { id },
    global: { plugins: [createPinia()], stubs: { RouterLink: RouterLinkStub } },
  })
  // fetchArticle の結果を待つ
  await flushPromises()
  return wrapper
}

// ストアが onAuthStateChanged に登録した関数を呼んで、Firebase からの知らせを再現する(ArticleListView.spec.ts と同じ)
async function notifyAuthState(user: User | null) {
  const listener = firebaseAuth.onAuthStateChanged.mock.lastCall?.[1]
  listener(user)
  // fetchMe の結果を待つ
  await flushPromises()
}

// 編集画面へのリンク。「一覧に戻る」もリンクなので、行き先で探す
function editLink(wrapper: VueWrapper) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.props('to') === '/articles/1/edit')
}

function deleteButton(wrapper: VueWrapper) {
  return wrapper.findAll('button').find((button) => button.text() === '削除')
}

// 「ブックマークする」か「ブックマークを外す」のボタン
function bookmarkButton(wrapper: VueWrapper) {
  return wrapper.findAll('button').find((button) => button.text().startsWith('ブックマーク'))
}

describe('ArticleDetailView', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    vi.mocked(fetchArticle).mockResolvedValue(article)
    vi.mocked(fetchMe).mockResolvedValue(me)
    vi.mocked(deleteArticle).mockResolvedValue()
    vi.mocked(fetchBookmarked).mockResolvedValue(false)
    // 確認のダイアログを偽物にする。テストの中では本物のダイアログを出せないため。true が OK、false がキャンセル
    vi.spyOn(window, 'confirm').mockReturnValue(true)
  })

  it('記事のタイトル、本文、投稿日時と、一覧画面へのリンクを表示する', async () => {
    const wrapper = await mountView('1')

    expect(fetchArticle).toHaveBeenCalledWith('1')
    expect(wrapper.find('h1').text()).toBe('タイトル')
    expect(wrapper.text()).toContain('本文')
    // Rails は UTC で返す。画面は日本時間で出す
    expect(wrapper.text()).toContain('2026/11/7 19:00:00')
    const backLink = wrapper.findAllComponents(RouterLinkStub).find((link) => link.props('to') === '/')
    expect(backLink?.text()).toBe('一覧に戻る')
  })

  it('記事のタグを、そのタグで絞り込んだ一覧へのリンクとして表示する', async () => {
    vi.mocked(fetchArticle).mockResolvedValue({ ...article, tag_names: ['rails', 'vue'] })

    const wrapper = await mountView('1')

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

  describe('編集・削除のボタン', () => {
    it('ログインしている会員の記事なら、編集画面へのリンクと、削除のボタンを表示する', async () => {
      const wrapper = await mountView()

      await notifyAuthState(member)

      expect(editLink(wrapper)?.text()).toBe('編集')
      expect(deleteButton(wrapper)).toBeDefined()
    })

    it('他人の記事なら、どちらも表示しない', async () => {
      vi.mocked(fetchMe).mockResolvedValue(otherMe)
      const wrapper = await mountView()

      await notifyAuthState(member)

      expect(editLink(wrapper)).toBeUndefined()
      expect(deleteButton(wrapper)).toBeUndefined()
    })

    it('未ログインなら、どちらも表示せず、ログインしている会員を取りにいかない', async () => {
      const wrapper = await mountView()

      await notifyAuthState(null)

      expect(editLink(wrapper)).toBeUndefined()
      expect(deleteButton(wrapper)).toBeUndefined()
      expect(fetchMe).not.toHaveBeenCalled()
    })

    it('画面を開いたまま、ログイン・ログアウトしたとき、表示を切り替える', async () => {
      const wrapper = await mountView()

      await notifyAuthState(member)
      expect(editLink(wrapper)).toBeDefined()
      expect(deleteButton(wrapper)).toBeDefined()

      await notifyAuthState(null)
      expect(editLink(wrapper)).toBeUndefined()
      expect(deleteButton(wrapper)).toBeUndefined()
    })

    it('ログインしている会員を取れなかった場合、どちらも表示せず、エラーも表示しない', async () => {
      vi.mocked(fetchMe).mockRejectedValue(new Error('401'))
      const wrapper = await mountView()

      await notifyAuthState(member)

      expect(editLink(wrapper)).toBeUndefined()
      expect(deleteButton(wrapper)).toBeUndefined()
      expect(wrapper.find('[role="alert"]').exists()).toBe(false)
    })
  })

  describe('ブックマーク', () => {
    // ブックマークの数が 3 の記事を開き、ログインする
    async function mountLoggedIn() {
      vi.mocked(fetchArticle).mockResolvedValue({ ...article, bookmarks_count: 3 })
      const wrapper = await mountView('1')
      await notifyAuthState(member)
      return wrapper
    }

    it('記事のブックマークの数を「ブックマーク 3」のように表示する', async () => {
      vi.mocked(fetchArticle).mockResolvedValue({ ...article, bookmarks_count: 3 })

      const wrapper = await mountView()

      expect(wrapper.text()).toContain('ブックマーク 3')
    })

    // 数は、1を足した 4 ではなく、API が返した数にする。ほかの会員が同時に付けた分も合わせるため
    it('ブックマークしていない記事なら「ブックマークする」を表示し、押したとき、ブックマークして、ボタンと数を変える', async () => {
      vi.mocked(createBookmark).mockResolvedValue(5)
      const wrapper = await mountLoggedIn()

      expect(fetchBookmarked).toHaveBeenCalledWith('1')
      expect(bookmarkButton(wrapper)?.text()).toBe('ブックマークする')

      await bookmarkButton(wrapper)!.trigger('click')
      await flushPromises()

      expect(createBookmark).toHaveBeenCalledWith('1')
      expect(bookmarkButton(wrapper)?.text()).toBe('ブックマークを外す')
      expect(wrapper.text()).toContain('ブックマーク 5')
    })

    it('ブックマーク済みの記事なら「ブックマークを外す」を表示し、押したとき、外して、ボタンと数を変える', async () => {
      vi.mocked(fetchBookmarked).mockResolvedValue(true)
      vi.mocked(deleteBookmark).mockResolvedValue(1)
      const wrapper = await mountLoggedIn()

      expect(bookmarkButton(wrapper)?.text()).toBe('ブックマークを外す')

      await bookmarkButton(wrapper)!.trigger('click')
      await flushPromises()

      expect(deleteBookmark).toHaveBeenCalledWith('1')
      expect(bookmarkButton(wrapper)?.text()).toBe('ブックマークする')
      expect(wrapper.text()).toContain('ブックマーク 1')
    })

    it('未ログインなら、ボタンを表示せず(数は表示する)、ブックマーク済みかを取りにいかない', async () => {
      vi.mocked(fetchArticle).mockResolvedValue({ ...article, bookmarks_count: 3 })
      const wrapper = await mountView()

      await notifyAuthState(null)

      expect(bookmarkButton(wrapper)).toBeUndefined()
      expect(wrapper.text()).toContain('ブックマーク 3')
      expect(fetchBookmarked).not.toHaveBeenCalled()
    })

    it('画面を開いたまま、ログイン・ログアウトしたとき、ボタンを表示する・消す', async () => {
      const wrapper = await mountView()
      expect(bookmarkButton(wrapper)).toBeUndefined()

      await notifyAuthState(member)
      expect(bookmarkButton(wrapper)?.text()).toBe('ブックマークする')

      await notifyAuthState(null)
      expect(bookmarkButton(wrapper)).toBeUndefined()
    })

    it('ブックマーク済みかを取れなかった場合、ボタンを表示せず、エラーも表示しない', async () => {
      vi.mocked(fetchBookmarked).mockRejectedValue(new Error('500'))

      const wrapper = await mountLoggedIn()

      expect(bookmarkButton(wrapper)).toBeUndefined()
      expect(wrapper.find('[role="alert"]').exists()).toBe(false)
    })

    it('付け外しに失敗した場合、「ブックマークを変更できませんでした」と表示し、ボタンと数を変えない', async () => {
      vi.mocked(createBookmark).mockRejectedValue(new Error('500'))
      const wrapper = await mountLoggedIn()

      await bookmarkButton(wrapper)!.trigger('click')
      await flushPromises()

      expect(wrapper.find('[role="alert"]').text()).toBe('ブックマークを変更できませんでした')
      expect(bookmarkButton(wrapper)?.text()).toBe('ブックマークする')
      expect(wrapper.text()).toContain('ブックマーク 3')
    })
  })

  describe('削除', () => {
    // 自分の記事を開き、削除のボタンを押す
    async function clickDelete() {
      const wrapper = await mountView('1')
      await notifyAuthState(member)
      await deleteButton(wrapper)!.trigger('click')
      // deleteArticle の結果を待つ
      await flushPromises()
      return wrapper
    }

    it('確認のダイアログで OK を選んだとき、記事を削除し、一覧画面に移る', async () => {
      await clickDelete()

      expect(window.confirm).toHaveBeenCalled()
      expect(deleteArticle).toHaveBeenCalledWith('1')
      expect(push).toHaveBeenCalledWith('/')
    })

    it('確認のダイアログでキャンセルを選んだ場合、記事を削除しない', async () => {
      vi.mocked(window.confirm).mockReturnValue(false)

      await clickDelete()

      expect(deleteArticle).not.toHaveBeenCalled()
      expect(push).not.toHaveBeenCalled()
    })

    it('削除に失敗した場合、「削除できませんでした」と表示し、画面を移らない', async () => {
      vi.mocked(deleteArticle).mockRejectedValue(new Error('500'))

      const wrapper = await clickDelete()

      expect(wrapper.find('[role="alert"]').text()).toBe('削除できませんでした')
      expect(push).not.toHaveBeenCalled()
    })
  })
})
