<script setup lang="ts">
import { shallowRef, watch } from 'vue'

import type { ArticleSummary, PageMeta } from '@/api/articles'
import { fetchBookmarks } from '@/api/bookmarks'
import BookmarkIcon from '@/components/BookmarkIcon.vue'

// router が、URL の ?page= を数にして props の page として渡す
const props = defineProps<{ page: number }>()

// 取ってくるまでは null。「まだ取っていない」と「記事が0件」を区別するため(一覧画面と同じ)
const articles = shallowRef<ArticleSummary[] | null>(null)
// ページの情報。表示には、props の page ではなく、API が実際に使ったページ番号(meta.page)を使う
const meta = shallowRef<PageMeta | null>(null)
const error = shallowRef<string | null>(null)

// Rails は UTC で返すので、日本時間に固定して出す。固定しないと、ブラウザと CI で表示が変わる
function formatDate(value: string) {
  return new Date(value).toLocaleString('ja-JP', { timeZone: 'Asia/Tokyo' })
}

// 例:
//   bookmarksRoute(2) → { path: '/bookmarks', query: { page: 2 } }(URL は /bookmarks?page=2)
//   bookmarksRoute()  → { path: '/bookmarks', query: {} }(URL は /bookmarks)
function bookmarksRoute(page?: number) {
  return { path: '/bookmarks', query: page ? { page } : {} }
}

// ページ番号が変わるたびに、そのページの記事を取ってくる。
// /bookmarks から /bookmarks?page=2 に移るとき、router は画面を作り直さず props だけを変えるので、watch で見張る(一覧画面と同じ)
watch(
  () => props.page,
  async (page) => {
    error.value = null
    try {
      const result = await fetchBookmarks({ page })
      articles.value = result.articles
      meta.value = result.meta
    } catch {
      error.value = 'ブックマークを取得できませんでした'
    }
  },
  { immediate: true },
)
</script>

<template>
  <section>
    <h1>ブックマークした記事</h1>
    <p v-if="error" role="alert">{{ error }}</p>
    <template v-else-if="articles && meta">
      <p v-if="meta.total_count === 0">ブックマークした記事はまだありません</p>
      <p v-else-if="articles.length === 0">
        このページには記事がありません。<RouterLink :to="bookmarksRoute()">1ページ目へ</RouterLink>
      </p>
      <article v-for="article in articles" :key="article.id">
        <h2><RouterLink :to="`/articles/${article.id}`">{{ article.title }}</RouterLink></h2>
        <p>{{ article.excerpt }}</p>
        <time :datetime="article.created_at">{{ formatDate(article.created_at) }}</time>
        <!-- タグを押すと、そのタグで絞り込んだ一覧画面に移る -->
        <ul v-if="article.tag_names.length > 0" class="tags">
          <li v-for="name in article.tag_names" :key="name">
            <RouterLink :to="{ path: '/', query: { tag: name } }">{{ name }}</RouterLink>
          </li>
        </ul>
        <!-- 画面には、アイコンと数だけが見える(一覧画面と同じ) -->
        <p><BookmarkIcon /><span class="visually-hidden">ブックマーク </span>{{ article.bookmarks_count }}</p>
      </article>
      <!-- 記事を表示しているときだけ、ページの表示と「前へ」「次へ」を出す -->
      <nav v-if="articles.length > 0" class="pagination" aria-label="ページ">
        <RouterLink v-if="meta.page > 1" :to="bookmarksRoute(meta.page - 1)">前へ</RouterLink>
        <span>{{ meta.page }} / {{ meta.total_pages }} ページ</span>
        <RouterLink v-if="meta.page < meta.total_pages" :to="bookmarksRoute(meta.page + 1)">次へ</RouterLink>
      </nav>
    </template>
    <!-- 取れなかったときも出すので、上の v-if の外に置く(詳細画面と同じ) -->
    <RouterLink to="/">一覧に戻る</RouterLink>
  </section>
</template>

<style scoped>
/* 「前へ」、ページの表示、「次へ」を横に並べ、間を空ける(一覧画面と同じ) */
.pagination {
  display: flex;
  gap: 1em;
}

/* 記事のタグを、行頭の点なしで横に並べる(一覧画面と同じ) */
.tags {
  display: flex;
  gap: 0.5em;
  padding: 0;
  list-style: none;
}
</style>
