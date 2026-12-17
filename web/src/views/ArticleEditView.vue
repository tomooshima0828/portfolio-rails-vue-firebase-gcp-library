<script setup lang="ts">
import { computed, onMounted, shallowRef } from 'vue'
import { useRouter } from 'vue-router'

import { fetchArticle, updateArticle, type Article, type ArticleErrors } from '@/api/articles'
import { fetchMe } from '@/api/me'
import { parseTagNames } from '@/utils/tags'

// router が、URL の :id を props の id として渡す(router の props: true)
const props = defineProps<{ id: string }>()

const router = useRouter()

// 取ってくるまでは undefined、記事がなければ null。取っている途中に「記事が見つかりません」と出さないため
const article = shallowRef<Article | null | undefined>(undefined)
// ログインしている会員の id(Rails の会員の ID)
const myMemberId = shallowRef<number | null>(null)
// 記事またはログインしている会員を取れなかったときの文
const loadError = shallowRef<string | null>(null)

// 自分の記事のときだけ、フォームを出す。他人の記事を守るのは API の役目で、ここは表示を決めるだけ
const isMine = computed(
  () => article.value != null && myMemberId.value === article.value.member_id,
)

const title = shallowRef('')
const body = shallowRef('')
// タグの欄の文字列。送るときに、区切ってタグの名前の配列にする(投稿画面と同じ)
const tags = shallowRef('')
// 送ってから応答が返るまで true。ボタンを2回押して、同じ更新を2回送るのを防ぐ
const submitting = shallowRef(false)
// 422 のときに Rails が返した、項目ごとのエラー
const fieldErrors = shallowRef<ArticleErrors>({})
// 422 以外で保存できなかったときの文
const error = shallowRef<string | null>(null)

// Rails の項目名を、画面の言葉にする(投稿画面と同じ)
const fieldLabels: Record<string, string> = { title: 'タイトル', body: '本文', tag_names: 'タグ' }

// 項目ごとのエラーを、「タイトル:can't be blank」の形の文の並びにする(投稿画面と同じ)
const fieldErrorMessages = computed(() =>
  Object.entries(fieldErrors.value).flatMap(([field, messages]) =>
    messages.map((message) => `${fieldLabels[field] ?? field}:${message}`),
  ),
)

// 記事とログインしている会員を同時に取る。2つは互いの結果を使わないので、順番に待たない。
// どちらか1つでも失敗すれば、Promise.all 全体が失敗するので、エラーは catch の1か所で扱える
onMounted(async () => {
  try {
    const [fetchedArticle, me] = await Promise.all([fetchArticle(props.id), fetchMe()])
    article.value = fetchedArticle
    myMemberId.value = me.id
    if (fetchedArticle) {
      title.value = fetchedArticle.title
      body.value = fetchedArticle.body
      // ['rails', 'vue'] を 'rails, vue' にする。そのまま保存すれば、parseTagNames で同じ配列に戻る
      tags.value = fetchedArticle.tag_names.join(', ')
    }
  } catch {
    loadError.value = '記事を取得できませんでした'
  }
})

async function submit() {
  submitting.value = true
  fieldErrors.value = {}
  error.value = null
  try {
    const result = await updateArticle(props.id, {
      title: title.value,
      body: body.value,
      tag_names: parseTagNames(tags.value),
    })
    if (result.ok) {
      await router.push(`/articles/${props.id}`)
      return
    }
    fieldErrors.value = result.errors
  } catch {
    error.value = '保存できませんでした'
  } finally {
    submitting.value = false
  }
}
</script>

<template>
  <section>
    <h1>記事を編集する</h1>
    <p v-if="loadError" role="alert">{{ loadError }}</p>
    <p v-else-if="article === null">記事が見つかりません</p>
    <p v-else-if="article && !isMine">この記事は編集できません</p>
    <template v-else-if="article">
      <form @submit.prevent="submit">
        <label>
          タイトル
          <input v-model="title" name="title" required maxlength="100" />
        </label>
        <label>
          本文
          <textarea v-model="body" name="body" required></textarea>
        </label>
        <!-- 5個まで、20文字までの確認は Rails が行い、422 のエラーとして表示する(投稿画面と同じ) -->
        <label>
          タグ(カンマ区切り)
          <input v-model="tags" name="tags" placeholder="rails, vue" />
        </label>
        <button type="submit" :disabled="submitting">保存する</button>
      </form>
      <ul v-if="fieldErrorMessages.length > 0">
        <li v-for="message in fieldErrorMessages" :key="message">{{ message }}</li>
      </ul>
      <p v-if="error" role="alert">{{ error }}</p>
    </template>
  </section>
</template>
