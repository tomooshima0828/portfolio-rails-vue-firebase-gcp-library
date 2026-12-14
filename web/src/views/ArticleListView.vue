<script setup lang="ts">
import { shallowRef, watch } from 'vue'

import { fetchArticles, type ArticleSummary, type PageMeta } from '@/api/articles'
import { useAuthStore } from '@/stores/auth'

// router が、URL の ?page= を数にして、props の page として渡す
const props = defineProps<{ page: number }>()

const authStore = useAuthStore()
// 取ってくるまでは null。「まだ取っていない」と「記事が0件」を区別するため
const articles = shallowRef<ArticleSummary[] | null>(null)
// ページの情報。表示には、props の page ではなく、API が実際に使ったページ番号(meta.page)を使う
const meta = shallowRef<PageMeta | null>(null)
const error = shallowRef<string | null>(null)

// Rails は UTC で返すので、日本時間に固定して出す。固定しないと、ブラウザと CI で表示が変わる
function formatDate(value: string) {
  return new Date(value).toLocaleString('ja-JP', { timeZone: 'Asia/Tokyo' })
}

// ページ番号が変わるたびに、そのページの記事を取ってくる。
// / から /?page=2 に移るとき、router は画面を作り直さず props の page だけを変えるので、
// onMounted(画面が出たときに1回だけ)ではなく、watch で見張る。immediate: true で、画面が出たときにも取る
watch(
  () => props.page,
  async (page) => {
    error.value = null
    try {
      const result = await fetchArticles(page)
      articles.value = result.articles
      meta.value = result.meta
    } catch {
      error.value = '記事を取得できませんでした'
    }
  },
  { immediate: true },
)
</script>

<template>
  <section>
    <h1>記事の一覧</h1>
    <RouterLink v-if="authStore.user" to="/articles/new">記事を書く</RouterLink>
    <p v-if="error" role="alert">{{ error }}</p>
    <template v-else-if="articles && meta">
      <p v-if="meta.total_count === 0">記事はまだありません</p>
      <p v-else-if="articles.length === 0">
        このページには記事がありません。<RouterLink to="/">1ページ目へ</RouterLink>
      </p>
      <article v-for="article in articles" :key="article.id">
        <h2><RouterLink :to="`/articles/${article.id}`">{{ article.title }}</RouterLink></h2>
        <p>{{ article.excerpt }}</p>
        <time :datetime="article.created_at">{{ formatDate(article.created_at) }}</time>
      </article>
      <!-- 記事を表示しているときだけ、ページの表示と「前へ」「次へ」を出す -->
      <nav v-if="articles.length > 0" class="pagination" aria-label="ページ">
        <RouterLink v-if="meta.page > 1" :to="`/?page=${meta.page - 1}`">前へ</RouterLink>
        <span>{{ meta.page }} / {{ meta.total_pages }} ページ</span>
        <RouterLink v-if="meta.page < meta.total_pages" :to="`/?page=${meta.page + 1}`">次へ</RouterLink>
      </nav>
    </template>
  </section>
</template>

<style scoped>
/* 「前へ」、ページの表示、「次へ」を横に並べ、間を空ける */
.pagination {
  display: flex;
  gap: 1em;
}
</style>
