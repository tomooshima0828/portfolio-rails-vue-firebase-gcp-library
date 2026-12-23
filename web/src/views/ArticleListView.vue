<script setup lang="ts">
import { shallowRef, watch } from 'vue'
import { useRouter } from 'vue-router'

import { fetchArticles, type ArticleSummary, type PageMeta } from '@/api/articles'
import BookmarkIcon from '@/components/BookmarkIcon.vue'
import PlusIcon from '@/components/PlusIcon.vue'
import { useAuthStore } from '@/stores/auth'

// router が、URL の ?page= を数にして props の page として、?tag= を props の tag として、?q= を props の q として、?sort= を props の sort として渡す。
// tag と q は、絞り込まないときは null。sort は、古い順のときは asc、新しい順のときは null
const props = defineProps<{ page: number; tag: string | null; q: string | null; sort: 'asc' | null }>()

const router = useRouter()
const authStore = useAuthStore()
// 取ってくるまでは null。「まだ取っていない」と「記事が0件」を区別するため
const articles = shallowRef<ArticleSummary[] | null>(null)
// ページの情報。表示には、props の page ではなく、API が実際に使ったページ番号(meta.page)を使う
const meta = shallowRef<PageMeta | null>(null)
const error = shallowRef<string | null>(null)
// 検索の欄に入力中の値。URL は「検索」を押したときだけ変える
const keyword = shallowRef(props.q ?? '')

// Rails は UTC で返すので、日本時間に固定して出す。固定しないと、ブラウザと CI で表示が変わる
function formatDate(value: string) {
  return new Date(value).toLocaleString('ja-JP', { timeZone: 'Asia/Tokyo' })
}

// 一覧画面の行き先に付ける項目。どれも省略できる。
// page を省略すると、ページ番号を付けない(1ページ目に移る)
type ListRouteParams = {
  page?: number
  tag?: string | null
  q?: string | null
  sort?: 'asc' | null
}

// 例:
//   listRoute({ page: 2, tag: 'rails', q: 'N+1', sort: 'asc' }) → URL は /?page=2&tag=rails&q=N%2B1&sort=asc
//   listRoute({ q: 'N+1' })                                    → URL は /?q=N%2B1
//   listRoute({ tag: null, q: null, sort: null })              → URL は /
function listRoute({ page, tag, q, sort }: ListRouteParams) {
  return {
    path: '/',
    query: {
      ...(page ? { page } : {}),
      ...(tag ? { tag } : {}),
      ...(q ? { q } : {}),
      ...(sort ? { sort } : {}),
    },
  }
}

// 検索の欄を送ったとき、タグと並び順を保ち、欄の語で絞り込んだ一覧の1ページ目に移る。
// 前後の空白は取る。空白だけなら、q を付けない(キーワードを外す)
function search() {
  router.push(listRoute({ tag: props.tag, q: keyword.value.trim(), sort: props.sort }))
}

// ブラウザの「戻る」などでキーワードが変わったとき、欄の値も、そのキーワードに入れ直す
watch(
  () => props.q,
  (q) => { keyword.value = q ?? '' },
)

// ページ番号、タグ、キーワード、並び順のどれかが変わるたびに、そのページの記事を取ってくる。
// / から /?page=2 や /?tag=rails に移るとき、router は画面を作り直さず props だけを変えるので、
// onMounted(画面が出たときに1回だけ)ではなく、watch で見張る。immediate: true で、画面が出たときにも取る
watch(
  () => [props.page, props.tag, props.q, props.sort] as const,
  async ([page, tag, q, sort]) => {
    error.value = null
    try {
      const result = await fetchArticles({ page, tag, q, sort })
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
    <RouterLink v-if="authStore.user" to="/articles/new" class="button button-primary"><PlusIcon />記事を書く</RouterLink>
    <!-- Enter キーでも送れるように form にする。.prevent で、ページの再読み込み(ブラウザの標準の送信)を止める -->
    <form @submit.prevent="search">
      <input v-model="keyword" type="search" aria-label="キーワード" />
      <button type="submit">検索</button>
    </form>
    <p v-if="tag">
      タグで絞り込み中:<span class="tag">{{ tag }}</span>
      <RouterLink :to="listRoute({ q, sort })" class="button button-small">タグを外す</RouterLink>
    </p>
    <p v-if="q">
      検索:{{ q }}
      <RouterLink :to="listRoute({ tag, sort })" class="button button-small">検索を外す</RouterLink>
    </p>
    <p v-if="error" role="alert">{{ error }}</p>
    <template v-else-if="articles && meta">
      <p v-if="meta.total_count === 0">
        {{ tag || q ? '条件に合う記事はありません' : '記事はまだありません' }}
      </p>
      <p v-else-if="articles.length === 0">
        このページには記事がありません。<RouterLink :to="listRoute({ tag, q, sort })">1ページ目へ</RouterLink>
      </p>
      <!-- 並び順の切り替え。今の並び順は文字だけ、もう一方は、その並び順の1ページ目へのリンクにする。
           RouterLink は、? より後ろを見ずに「今の画面」と判断し、aria-current="page" を付けるので、false に変える -->
      <p v-if="articles.length > 0" class="sort">
        <!-- 新しい順のとき(最初の表示) -->
        <template v-if="sort === null">
          <span aria-current="true">新しい順</span>
          <RouterLink aria-current-value="false" :to="listRoute({ tag, q, sort: 'asc' })">古い順</RouterLink>
        </template>
        <!-- 古い順のとき(sort === 'asc') -->
        <template v-else>
          <RouterLink aria-current-value="false" :to="listRoute({ tag, q })">新しい順</RouterLink>
          <span aria-current="true">古い順</span>
        </template>
      </p>
      <article v-for="article in articles" :key="article.id">
        <h2><RouterLink :to="`/articles/${article.id}`">{{ article.title }}</RouterLink></h2>
        <p>{{ article.excerpt }}</p>
        <time :datetime="article.created_at">{{ formatDate(article.created_at) }}</time>
        <!-- タグを押すと、並び順を保ち、そのタグで絞り込んだ一覧に移る。絞り込み中のタグには、active-tag を付けて色を変える -->
        <ul v-if="article.tag_names.length > 0" class="tags">
          <li v-for="name in article.tag_names" :key="name">
            <RouterLink :to="listRoute({ tag: name, sort })" :class="{ 'active-tag': name === tag }">{{ name }}</RouterLink>
          </li>
        </ul>
        <!-- 画面には、アイコンと数だけが見える。「ブックマーク」の文字は、読み上げソフトに何の数かを伝えるために残す -->
        <p><BookmarkIcon /><span class="visually-hidden">ブックマーク </span>{{ article.bookmarks_count }}</p>
      </article>
      <!-- 記事を表示しているときだけ、ページの表示と「前へ」「次へ」を出す -->
      <nav v-if="articles.length > 0" class="pagination" aria-label="ページ">
        <RouterLink v-if="meta.page > 1" class="button" :to="listRoute({ page: meta.page - 1, tag, q, sort })">前へ</RouterLink>
        <span>{{ meta.page }} / {{ meta.total_pages }} ページ</span>
        <RouterLink v-if="meta.page < meta.total_pages" class="button" :to="listRoute({ page: meta.page + 1, tag, q, sort })">次へ</RouterLink>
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

/* 「新しい順」と「古い順」を横に並べる。今の並び順は白、もう一方はグレーの背景にする */
.sort {
  display: flex;
  gap: 8px;
}

.sort > * {
  padding: 4px 12px;
  color: var(--color-text);
  background: var(--color-line);
  border: 1px solid transparent;
  border-radius: 8px;
  font-size: 0.875rem;
  text-decoration: none;
}

.sort a:hover {
  border-color: var(--color-link);
}

.sort [aria-current='true'] {
  color: var(--color-background);
  background: var(--color-heading);
}

/* 記事のタグを、行頭の点なしで横に並べる */
.tags {
  display: flex;
  gap: 0.5em;
  padding: 0;
  list-style: none;
}
</style>
