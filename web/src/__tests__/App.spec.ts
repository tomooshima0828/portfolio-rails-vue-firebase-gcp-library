import { describe, it, expect, vi, beforeEach, afterEach } from 'vitest'
import { flushPromises, mount, RouterLinkStub, type VueWrapper } from '@vue/test-utils'
import { createPinia } from 'pinia'
import type { User } from 'firebase/auth'

import App from '../App.vue'

// Firebase の SDK を偽物に差し替える。本物の Firebase には通信しない。
// vi.mock は import より先に動くので、偽物は vi.hoisted で先に作っておく
const firebaseAuth = vi.hoisted(() => ({
  onAuthStateChanged: vi.fn(),
  signInWithPopup: vi.fn(),
  signOut: vi.fn(),
  GoogleAuthProvider: class {},
}))
vi.mock('firebase/auth', () => firebaseAuth)
vi.mock('@/firebase', () => ({ auth: { name: 'fake-auth' } }))

// 画面を移す頼み(router.push)を受け取る偽物(ArticleNewView.spec.ts と同じ)
const push = vi.hoisted(() => vi.fn())
// 今開いている画面(useRoute が返すもの)の偽物。テストごとに path を変える
const route = vi.hoisted(() => ({ path: '/' }))
vi.mock('vue-router', () => ({ useRouter: () => ({ push }), useRoute: () => route }))

// ストアが onAuthStateChanged に登録した関数を呼んで、Firebase からの知らせを再現する
async function notifyAuthState(user: User | null) {
  const listener = firebaseAuth.onAuthStateChanged.mock.lastCall?.[1]
  listener(user)
  await flushPromises()
}

// <RouterView> は、何も描かない偽物にする。差し込まれる画面は、それぞれのテストで確かめている。
// RouterLink は、本物の router なしで描けるように、行き先(to)だけを持つ偽物にする
function mountApp() {
  return mount(App, {
    global: { plugins: [createPinia()], stubs: { RouterView: true, RouterLink: RouterLinkStub } },
  })
}

// ヘッダーの「ブックマーク」リンク
function bookmarksLink(wrapper: VueWrapper) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.text() === 'ブックマーク')
}

// ヘッダーの「一覧に戻る」リンク
function backToListLink(wrapper: VueWrapper) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.text() === '一覧に戻る')
}

// ヘッダーのサービス名のリンク
function siteNameLink(wrapper: VueWrapper) {
  return wrapper.findAllComponents(RouterLinkStub).find((link) => link.text() === 'Knowledge Library')
}

const member = { uid: 'uid-1' } as User

describe('App', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    route.path = '/'
  })

  it('ログインの状態に関係なく、一覧画面へのリンク「Knowledge Library」を出す', async () => {
    const wrapper = mountApp()
    // ログイン状態の確認中
    expect(siteNameLink(wrapper)?.props('to')).toBe('/')

    await notifyAuthState(null)
    expect(siteNameLink(wrapper)?.props('to')).toBe('/')

    await notifyAuthState(member)
    expect(siteNameLink(wrapper)?.props('to')).toBe('/')
  })

  it('ログイン状態の確認中は、ボタンを出さない', () => {
    const wrapper = mountApp()

    // あえて notifyAuthState を呼ばない。Firebase の最初の知らせがまだ届いていない「確認中」の状態になる

    expect(wrapper.find('button').exists()).toBe(false)
  })

  it('未ログインのとき、「Google でログイン」のボタンを出す', async () => {
    const wrapper = mountApp()

    await notifyAuthState(null)

    expect(wrapper.find('button').text()).toBe('Google でログイン')
  })

  it('ログインのボタンを押したとき、Google のポップアップでログインする', async () => {
    const wrapper = mountApp()
    await notifyAuthState(null)

    await wrapper.find('button').trigger('click')

    expect(firebaseAuth.signInWithPopup).toHaveBeenCalled()
  })

  it('ログイン中は、ログアウトのボタンを出す', async () => {
    const wrapper = mountApp()

    await notifyAuthState(member)

    expect(wrapper.find('button').text()).toBe('ログアウト')
  })

  it('ログアウトのボタンを押したとき、ログアウトして一覧画面に移る', async () => {
    const wrapper = mountApp()
    await notifyAuthState(member)

    await wrapper.find('button').trigger('click')
    await flushPromises()

    expect(firebaseAuth.signOut).toHaveBeenCalled()
    expect(push).toHaveBeenCalledWith('/')
  })

  it('ログイン中は、ブックマークの一覧の画面への「ブックマーク」リンクを出す', async () => {
    const wrapper = mountApp()

    await notifyAuthState(member)

    expect(bookmarksLink(wrapper)?.props('to')).toBe('/bookmarks')
    expect(backToListLink(wrapper)).toBeUndefined()
  })

  it('ブックマークの一覧の画面を開いているとき、「ブックマーク」の代わりに、一覧画面への「一覧に戻る」リンクを出す', async () => {
    route.path = '/bookmarks'
    const wrapper = mountApp()

    await notifyAuthState(member)

    expect(backToListLink(wrapper)?.props('to')).toBe('/')
    expect(bookmarksLink(wrapper)).toBeUndefined()
  })

  it('未ログインのときと、ログイン状態の確認中は、「ブックマーク」リンクを出さない', async () => {
    const wrapper = mountApp()
    expect(bookmarksLink(wrapper)).toBeUndefined()

    await notifyAuthState(null)

    expect(bookmarksLink(wrapper)).toBeUndefined()
  })
})

describe('App の Development の表示', () => {
  // 切り替えた DEV を、テストのたびに元に戻す
  afterEach(() => {
    vi.unstubAllEnvs()
  })

  it('Vite の開発サーバーで動いているとき、「Development」と表示する', () => {
    vi.stubEnv('DEV', true)

    expect(mountApp().text()).toContain('Development')
  })

  it('ビルドしたもので動いているとき、「Development」を表示しない', () => {
    vi.stubEnv('DEV', false)

    expect(mountApp().text()).not.toContain('Development')
  })
})
