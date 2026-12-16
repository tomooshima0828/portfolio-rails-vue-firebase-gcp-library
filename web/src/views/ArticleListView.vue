<script setup lang="ts">
import { shallowRef, watch } from 'vue'

import { fetchArticles, type ArticleSummary, type PageMeta } from '@/api/articles'
import { useAuthStore } from '@/stores/auth'

// router が、URL の ?page= を数にして props の page として、?tag= を props の tag として渡す。
// tag は、絞り込まないときは null
const props = defineProps<{ page: number; tag: string | null }>()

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

// 一覧へのリンクの行き先。絞り込んでいるときはタグを保ち、page を渡したときはページ番号も付ける。
// 文字列ではなく { path, query } で渡すと、日本語や & を含むタグも、router が1つの値に変換する
function listLink(page?: number) {
  return {
    path: '/',
    query: {
      ...(props.tag ? { tag: props.tag } : {}),
      ...(page ? { page } : {}),
    },
  }
}

// ページ番号か絞り込むタグが変わるたびに、そのページの記事を取ってくる。
// / から /?page=2 や /?tag=rails に移るとき、router は画面を作り直さず props だけを変えるので、
// onMounted(画面が出たときに1回だけ)ではなく、watch で見張る。immediate: true で、画面が出たときにも取る
watch(
  () => [props.page, props.tag] as const,
  async ([page, tag]) => {
    error.value = null
    try {
      const result = await fetchArticles(page, tag)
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
    <p v-if="tag">タグ:{{ tag }} <RouterLink to="/">絞り込みを外す</RouterLink></p>
    <p v-if="error" role="alert">{{ error }}</p>
    <template v-else-if="articles && meta">
      <p v-if="meta.total_count === 0">
        {{ tag ? 'このタグの記事はありません' : '記事はまだありません' }}
      </p>
      <p v-else-if="articles.length === 0">
        このページには記事がありません。<RouterLink :to="listLink()">1ページ目へ</RouterLink>
      </p>
      <article v-for="article in articles" :key="article.id">
        <h2><RouterLink :to="`/articles/${article.id}`">{{ article.title }}</RouterLink></h2>
        <p>{{ article.excerpt }}</p>
        <time :datetime="article.created_at">{{ formatDate(article.created_at) }}</time>
        <!-- タグを押すと、そのタグで絞り込んだ一覧に移る -->
        <ul v-if="article.tag_names.length > 0" class="tags">
          <li v-for="name in article.tag_names" :key="name">
            <RouterLink :to="{ path: '/', query: { tag: name } }">{{ name }}</RouterLink>
          </li>
        </ul>
      </article>
      <!-- 記事を表示しているときだけ、ページの表示と「前へ」「次へ」を出す -->
      <nav v-if="articles.length > 0" class="pagination" aria-label="ページ">
        <RouterLink v-if="meta.page > 1" :to="listLink(meta.page - 1)">前へ</RouterLink>
        <span>{{ meta.page }} / {{ meta.total_pages }} ページ</span>
        <RouterLink v-if="meta.page < meta.total_pages" :to="listLink(meta.page + 1)">次へ</RouterLink>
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

/* 記事のタグを、行頭の点なしで横に並べる */
.tags {
  display: flex;
  gap: 0.5em;
  padding: 0;
  list-style: none;
}
</style>
