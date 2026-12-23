<script setup lang="ts">
import { computed, onMounted, shallowRef, watch } from 'vue'
import { useRouter } from 'vue-router'

import { deleteArticle, fetchArticle, type Article } from '@/api/articles'
import { createBookmark, deleteBookmark, fetchBookmarked } from '@/api/bookmarks'
import { fetchMe } from '@/api/me'
import BookmarkIcon from '@/components/BookmarkIcon.vue'
import { useAuthStore } from '@/stores/auth'

// router が、URL の :id を props の id として渡す(router の props: true)
const props = defineProps<{ id: string }>()

const router = useRouter()
const authStore = useAuthStore()

// 取ってくるまでは undefined、記事がなければ null。取っている途中に「記事が見つかりません」と出さないため
const article = shallowRef<Article | null | undefined>(undefined)
const error = shallowRef<string | null>(null)
// ログインしている会員の id(Rails の会員の ID)。未ログイン、または取れなかったときは null
const myMemberId = shallowRef<number | null>(null)
// 削除に失敗したときの文
const deleteError = shallowRef<string | null>(null)
// ブックマーク済みか。未ログイン、または取れなかったときは null で、ブックマークのボタンを出さない
const bookmarked = shallowRef<boolean | null>(null)
// ブックマークの付け外しに失敗したときの文
const bookmarkError = shallowRef<string | null>(null)

// 自分の記事のときだけ、編集・削除のボタンを出す。他人の記事を守るのは API の役目で、ここは表示を決めるだけ
const isMine = computed(
  () => article.value != null && myMemberId.value === article.value.member_id,
)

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

// ログイン状態が変わるたびに、ログインしている会員の id を取り直す。
// 画面を開いた直後は、SDK がログイン状態をまだ読み込んでいないことがあるため、一度だけでなく見張り続ける
watch(
  () => authStore.user,
  async (user) => {
    myMemberId.value = null
    if (!user) return
    try {
      myMemberId.value = (await fetchMe()).id
    } catch {
      // 取れなければ、ボタンを出さないだけにする。記事を読むことには影響しないので、エラーは出さない
    }
  },
  { immediate: true },
)

// ログイン状態が変わるたびに、ブックマーク済みかを取り直す(会員の id と同じ理由で、見張り続ける)
watch(
  () => authStore.user,
  async (user) => {
    bookmarked.value = null
    if (!user) return
    try {
      bookmarked.value = await fetchBookmarked(props.id)
    } catch {
      // 取れなければ、ボタンを出さないだけにする。記事を読むことには影響しないので、エラーは出さない
    }
  },
  { immediate: true },
)

// ブックマークを付ける、または外す。数は、1を足し引きせず、API が返した数にする。
// ほかの会員が同時に付け外しした分も合わせるため。失敗したときは、ボタンと数を変えない
async function toggleBookmark() {
  if (!article.value) return
  bookmarkError.value = null
  try {
    const count = bookmarked.value ? await deleteBookmark(props.id) : await createBookmark(props.id)
    bookmarked.value = !bookmarked.value
    // article は shallowRef なので、中の1項目を書き換えても画面は変わらない。記事ごと入れ替える
    article.value = { ...article.value, bookmarks_count: count }
  } catch {
    bookmarkError.value = 'ブックマークを変更できませんでした'
  }
}

// 確認のダイアログで OK を選んだときだけ削除し、一覧画面に移る
async function remove() {
  if (!window.confirm('この記事を削除しますか?')) return
  deleteError.value = null
  try {
    await deleteArticle(props.id)
    await router.push('/')
  } catch {
    deleteError.value = '削除できませんでした'
  }
}
</script>

<template>
  <section>
    <p v-if="error" role="alert">{{ error }}</p>
    <p v-else-if="article === null">記事が見つかりません</p>
    <article v-else-if="article">
      <h1>{{ article.title }}</h1>
      <time :datetime="article.created_at">{{ formatDate(article.created_at) }}</time>
      <!-- タグを押すと、そのタグで絞り込んだ一覧に移る(一覧画面と同じ) -->
      <ul v-if="article.tag_names.length > 0" class="tags">
        <li v-for="name in article.tag_names" :key="name">
          <RouterLink :to="{ path: '/', query: { tag: name } }">{{ name }}</RouterLink>
        </li>
      </ul>
      <!-- 画面には、アイコンと数だけが見える(一覧画面と同じ) -->
      <p><BookmarkIcon /><span class="visually-hidden">ブックマーク </span>{{ article.bookmarks_count }}</p>
      <button v-if="bookmarked !== null" type="button" @click="toggleBookmark">
        <BookmarkIcon />{{ bookmarked ? 'ブックマークを外す' : 'ブックマークする' }}
      </button>
      <p v-if="bookmarkError" role="alert">{{ bookmarkError }}</p>
      <p class="body">{{ article.body }}</p>
      <div v-if="isMine">
        <RouterLink :to="`/articles/${article.id}/edit`" class="button">編集</RouterLink>
        <button type="button" @click="remove">削除</button>
      </div>
      <p v-if="deleteError" role="alert">{{ deleteError }}</p>
    </article>
    <RouterLink to="/" class="button">一覧に戻る</RouterLink>
  </section>
</template>

<style scoped>
/* 本文の改行を、改行のまま表示する。本文を HTML として埋め込む v-html は、XSS の危険があるので使わない */
.body {
  white-space: pre-wrap;
}

/* 記事のタグを、行頭の点なしで横に並べる(一覧画面と同じ) */
.tags {
  display: flex;
  gap: 0.5em;
  padding: 0;
  list-style: none;
}
</style>
