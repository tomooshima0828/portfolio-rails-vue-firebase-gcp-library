import { createRouter, createWebHistory, type LocationQueryValue } from 'vue-router'

import { auth } from '@/firebase'
import ArticleDetailView from '@/views/ArticleDetailView.vue'
import ArticleEditView from '@/views/ArticleEditView.vue'
import ArticleListView from '@/views/ArticleListView.vue'
import ArticleNewView from '@/views/ArticleNewView.vue'
import BookmarkListView from '@/views/BookmarkListView.vue'

// 例:
//   ?tag=rails     → 'rails'
//   ?q=N%2B1       → 'N+1'(router が元に戻した値)
//   ?tag=、tag なし → null(絞り込まない)
//   ?tag=a&tag=b   → null(複数あると配列になる)
function queryValue(value: LocationQueryValue | LocationQueryValue[] | undefined): string | null {
  return typeof value === 'string' && value !== '' ? value : null
}

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes: [
    {
      path: '/',
      component: ArticleListView,
      // URL の ?page= を数にして、画面の props の page として渡す。数にできなければ 1 にする。
      // route は、Vue Router が URL を読んで自動で作り、この関数を呼ぶときに渡す(?page=2 なら route.query.page は "2")。
      // 2.5 や -1 などが正しいページかの判断は、API が行う(画面は API が返したページ番号を表示に使う)
      props: (route) => ({
        page: Number(route.query.page) || 1,
        // ?tag= と ?q= の値を渡す。router は、%2B などの変換を元に戻した値を route.query に入れる
        tag: queryValue(route.query.tag),
        q: queryValue(route.query.q),
        // asc(古い順)以外は、null(新しい順)にする
        sort: route.query.sort === 'asc' ? 'asc' : null,
      }),
    },
    // ログインが必要な画面には requiresAuth を付ける。下のガードがこれを見る
    { path: '/articles/new', component: ArticleNewView, meta: { requiresAuth: true } },
    // URL の :id を、画面の props の id として渡す
    { path: '/articles/:id', component: ArticleDetailView, props: true },
    {
      path: '/articles/:id/edit',
      component: ArticleEditView,
      props: true,
      meta: { requiresAuth: true },
    },
    {
      path: '/bookmarks',
      component: BookmarkListView,
      // 一覧画面と同じく、URL の ?page= を数にして渡す。数にできなければ 1 にする
      props: (route) => ({ page: Number(route.query.page) || 1 }),
      meta: { requiresAuth: true },
    },
  ],
  // 画面を移ったとき、先頭から表示する。「次へ」は一覧の下にあるので、何もしないと下までスクロールしたままになる。
  // ブラウザの「戻る」「進む」のときは、前にいた位置(savedPosition)に戻す
  scrollBehavior(_to, _from, savedPosition) {
    return savedPosition ?? { top: 0 }
  },
})

// 画面を開く前に通る関所。ログインが必要な画面は、未ログインなら一覧画面に移す
router.beforeEach(async (to) => {
  if (!to.meta.requiresAuth) return
  // 開き直した直後は、SDK が保存したログイン状態をまだ読み込んでいない。読み込み終わるまで待つ
  await auth.authStateReady()
  if (!auth.currentUser) return '/'
})

export default router
