<script setup lang="ts">
import { onMounted, shallowRef } from 'vue'

import { fetchArticle, type Article } from '@/api/articles'

// router が、URL の :id を props の id として渡す(router の props: true)
const props = defineProps<{ id: string }>()

// 取ってくるまでは undefined、記事がなければ null。取っている途中に「記事が見つかりません」と出さないため
const article = shallowRef<Article | null | undefined>(undefined)
const error = shallowRef<string | null>(null)

// Rails は UTC で返すので、日本時間に固定して出す。固定しないと、ブラウザと CI で表示が変わる
function formatDate(value: string) {
  return new Date(value).toLocaleString('ja-JP', { timeZone: 'Asia/Tokyo' })
}

// 画面が出たときに、記事を1件取ってくる
onMounted(async () => {
  try {
    article.value = await fetchArticle(props.id)
  } catch {
    error.value = '記事を取得できませんでした'
  }
})
</script>

<template>
  <section>
    <p v-if="error" role="alert">{{ error }}</p>
    <p v-else-if="article === null">記事が見つかりません</p>
    <article v-else-if="article">
      <h1>{{ article.title }}</h1>
      <time :datetime="article.created_at">{{ formatDate(article.created_at) }}</time>
      <p class="body">{{ article.body }}</p>
    </article>
    <RouterLink to="/">一覧に戻る</RouterLink>
  </section>
</template>

<style scoped>
/* 本文の改行を、改行のまま表示する。本文を HTML として埋め込む v-html は、XSS の危険があるので使わない */
.body {
  white-space: pre-wrap;
}
</style>
