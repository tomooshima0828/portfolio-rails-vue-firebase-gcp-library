import { describe, it, expect, vi, beforeEach } from 'vitest'
import { flushPromises } from '@vue/test-utils'

import router from '..'

// Firebase の Auth を偽物に差し替える。currentUser に会員を入れると、ログイン中として扱われる
const fakeAuth = vi.hoisted(() => ({
  currentUser: null as object | null,
  authStateReady: vi.fn(),
}))
vi.mock('@/firebase', () => ({ auth: fakeAuth }))

// 画面の中身は、このテストでは使わない。何も描かない画面に差し替える
vi.mock('@/views/ArticleListView.vue', () => ({ default: { render: () => null } }))
vi.mock('@/views/ArticleNewView.vue', () => ({ default: { render: () => null } }))
vi.mock('@/views/ArticleDetailView.vue', () => ({ default: { render: () => null } }))
vi.mock('@/views/ArticleEditView.vue', () => ({ default: { render: () => null } }))
vi.mock('@/views/BookmarkListView.vue', () => ({ default: { render: () => null } }))

// 今開いている画面の、登録したときのパス。登録していないパスに移った場合は undefined になる
// (router は、登録していないパスにも移れてしまうため、currentRoute.value.path では確かめられない)
function openedRoutePath() {
  return router.currentRoute.value.matched[0]?.path
}

describe('ログインのガード', () => {
  beforeEach(async () => {
    fakeAuth.currentUser = null
    fakeAuth.authStateReady.mockResolvedValue(undefined)
    // router はテストの間で1つを使い回すので、毎回、一覧画面から始める
    await router.push('/')
  })

  it('未ログインの会員が /articles/new を開いたとき、一覧画面に移す', async () => {
    await router.push('/articles/new')

    expect(openedRoutePath()).toBe('/')
  })

  it('ログインしている会員が /articles/new を開いたとき、投稿画面を開く', async () => {
    fakeAuth.currentUser = { uid: 'uid-1' }

    await router.push('/articles/new')

    expect(openedRoutePath()).toBe('/articles/new')
  })

  it('未ログインの会員が /articles/:id を開いたとき、詳細画面を開く', async () => {
    await router.push('/articles/1')

    expect(openedRoutePath()).toBe('/articles/:id')
  })

  it('未ログインの会員が /articles/:id/edit を開いたとき、一覧画面に移す', async () => {
    await router.push('/articles/1/edit')

    expect(openedRoutePath()).toBe('/')
  })

  it('ログインしている会員が /articles/:id/edit を開いたとき、詳細画面ではなく編集画面を開く', async () => {
    fakeAuth.currentUser = { uid: 'uid-1' }

    await router.push('/articles/1/edit')

    expect(openedRoutePath()).toBe('/articles/:id/edit')
  })

  it('未ログインの会員が /bookmarks を開いたとき、一覧画面に移す', async () => {
    await router.push('/bookmarks')

    expect(openedRoutePath()).toBe('/')
  })

  it('ログインしている会員が /bookmarks を開いたとき、ブックマークの一覧の画面を開く', async () => {
    fakeAuth.currentUser = { uid: 'uid-1' }

    await router.push('/bookmarks')

    expect(openedRoutePath()).toBe('/bookmarks')
  })

  it('ログイン状態の確認が終わるのを待ってから、開くかどうかを決める', async () => {
    // 確認が終わったと知らせる関数を、テストの側で持っておく
    let finishCheck!: () => void
    fakeAuth.authStateReady.mockReturnValue(
      new Promise<void>((resolve) => {
        finishCheck = resolve
      }),
    )

    const navigation = router.push('/articles/new')
    await flushPromises()
    // 確認中は、まだどの画面にも移らない
    expect(openedRoutePath()).toBe('/')

    // 確認が終わり、ログインしていると分かった
    fakeAuth.currentUser = { uid: 'uid-1' }
    finishCheck()
    await navigation

    expect(openedRoutePath()).toBe('/articles/new')
  })
})

// 一覧画面そのものは描かないので、router に登録した props の関数を、開いた URL で呼んで、渡す値を確かめる
function listViewProps() {
  const route = router.currentRoute.value
  const props = route.matched[0]!.props.default as (to: typeof route) => Record<string, unknown>
  return props(route)
}

describe('一覧画面に渡すページ番号とタグとキーワードと並び順', () => {
  beforeEach(async () => {
    fakeAuth.authStateReady.mockResolvedValue(undefined)
    await router.push('/articles/1')
  })

  it('/?page=2 を開いたとき、一覧画面にページ番号 2 を渡す', async () => {
    await router.push('/?page=2')

    expect(listViewProps()).toEqual({ page: 2, tag: null, q: null, sort: null })
  })

  it('/ を開いたとき、一覧画面にページ番号 1 を渡す', async () => {
    await router.push('/')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
  })

  it('page が数でない場合(/?page=abc)、一覧画面にページ番号 1 を渡す', async () => {
    await router.push('/?page=abc')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
  })

  it('/?tag=rails を開いたとき、一覧画面にタグ rails を渡す', async () => {
    await router.push('/?tag=rails')

    expect(listViewProps()).toEqual({ page: 1, tag: 'rails', q: null, sort: null })
  })

  it('/?page=2&tag=rails を開いたとき、一覧画面にページ番号 2 とタグ rails を渡す', async () => {
    await router.push('/?page=2&tag=rails')

    expect(listViewProps()).toEqual({ page: 2, tag: 'rails', q: null, sort: null })
  })

  it('tag が空の場合(/?tag=)、一覧画面にタグとして null を渡す', async () => {
    await router.push('/?tag=')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
  })

  // 一覧画面と詳細画面のタグのリンクは、この形で行き先を作る。router が変換した URL を、元のタグに読み戻せることを確かめる
  it('日本語や & を含むタグへのリンクで開いたとき、一覧画面に元のタグを渡す', async () => {
    await router.push({ path: '/', query: { tag: 'a&b テスト' } })

    expect(listViewProps()).toEqual({ page: 1, tag: 'a&b テスト', q: null, sort: null })
  })

  // 絞り込みは1つのタグだけ。画面がこの URL を作ることはないので、手で打った場合は絞り込まない
  it('tag が複数ある場合(/?tag=a&tag=b)、一覧画面にタグとして null を渡す', async () => {
    await router.push('/?tag=a&tag=b')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
  })

  // URL の %2B は、+ に戻して渡す。戻さないと、一覧画面の欄に %2B と出る
  it('/?q=N%2B1 を開いたとき、一覧画面にキーワード N+1 を渡す', async () => {
    await router.push('/?q=N%2B1')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: 'N+1', sort: null })
  })

  it('/?page=2&tag=rails&q=Rails を開いたとき、一覧画面にページ番号とタグとキーワードを渡す', async () => {
    await router.push('/?page=2&tag=rails&q=Rails')

    expect(listViewProps()).toEqual({ page: 2, tag: 'rails', q: 'Rails', sort: null })
  })

  // 一覧画面で検索したときは、この形で行き先を作る。router が変換した URL を、元のキーワードに読み戻せることを確かめる
  it('日本語や空白や & や # を含むキーワードで開いたとき、一覧画面に元のキーワードを渡す', async () => {
    await router.push({ path: '/', query: { q: 'N+1 &#テスト' } })

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: 'N+1 &#テスト', sort: null })
  })

  it('q が空の場合(/?q=)、一覧画面にキーワードとして null を渡す', async () => {
    await router.push('/?q=')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
  })

  // 画面がこの URL を作ることはないので、手で打った場合は絞り込まない
  it('q が複数ある場合(/?q=a&q=b)、一覧画面にキーワードとして null を渡す', async () => {
    await router.push('/?q=a&q=b')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
  })

  it('/?sort=asc を開いたとき、一覧画面に並び順 asc を渡す', async () => {
    await router.push('/?sort=asc')

    expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: 'asc' })
  })

  it('/?page=2&tag=rails&q=Rails&sort=asc を開いたとき、一覧画面にすべての値を渡す', async () => {
    await router.push('/?page=2&tag=rails&q=Rails&sort=asc')

    expect(listViewProps()).toEqual({ page: 2, tag: 'rails', q: 'Rails', sort: 'asc' })
  })

  // null は新しい順。sort がない場合は、上の / を開くテストで確かめている
  it.each(['/?sort=', '/?sort=desc', '/?sort=abc', '/?sort=asc&sort=asc'])(
    'sort が asc の1つだけでない場合(%s)、一覧画面に並び順として null を渡す',
    async (url) => {
      await router.push(url)

      expect(listViewProps()).toEqual({ page: 1, tag: null, q: null, sort: null })
    },
  )
})

// 画面に渡す props の確かめ方は、一覧画面と同じ
const bookmarkListViewProps = listViewProps

describe('ブックマークの一覧の画面に渡すページ番号', () => {
  beforeEach(async () => {
    // /bookmarks はログインが必要なので、ログインしている会員として開く
    fakeAuth.currentUser = { uid: 'uid-1' }
    fakeAuth.authStateReady.mockResolvedValue(undefined)
    await router.push('/articles/1')
  })

  it('/bookmarks?page=2 を開いたとき、ページ番号 2 を渡す', async () => {
    await router.push('/bookmarks?page=2')

    expect(bookmarkListViewProps()).toEqual({ page: 2 })
  })

  it('/bookmarks を開いたとき、ページ番号 1 を渡す', async () => {
    await router.push('/bookmarks')

    expect(bookmarkListViewProps()).toEqual({ page: 1 })
  })

  it('page が数でない場合(/bookmarks?page=abc)、ページ番号 1 を渡す', async () => {
    await router.push('/bookmarks?page=abc')

    expect(bookmarkListViewProps()).toEqual({ page: 1 })
  })
})
