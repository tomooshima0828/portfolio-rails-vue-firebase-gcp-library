<script setup lang="ts">
import { computed, shallowRef } from 'vue'
import { useRoute, useRouter } from 'vue-router'

import { useAuthStore } from '@/stores/auth'

// Vite の開発サーバーでは true、npm run build で作ったもの(本番)では false
const isDevelopment = import.meta.env.DEV

const authStore = useAuthStore()
const router = useRouter()
const route = useRoute()
// ブックマークの一覧の画面を開いているか。path は ? より後ろを含まないので、/bookmarks?page=2 でも true
const isBookmarksPage = computed(() => route.path === '/bookmarks')
const error = shallowRef<string | null>(null)

async function signIn() {
  error.value = null
  try {
    await authStore.signIn()
  } catch {
    error.value = 'ログインできませんでした'
  }
}

// ログアウトしたら一覧画面に移す。ガードは画面を開くときにしか働かないので、投稿画面に残らないようにする
async function signOut() {
  await authStore.signOut()
  await router.push('/')
}
</script>

<template>
  <header>
    <RouterLink to="/" class="site-name">Knowledge Library</RouterLink>
    <p v-if="isDevelopment" class="env-label">Development</p>
    <!-- ログイン状態の確認が終わるまでは、ボタンを出さない -->
    <template v-if="authStore.authStateReady">
      <template v-if="authStore.user">
        <!-- ブックマークの一覧の画面では、一覧画面に戻るリンクに変える -->
        <RouterLink v-if="isBookmarksPage" to="/" class="button button-back">一覧に戻る</RouterLink>
        <RouterLink v-else to="/bookmarks" class="button button-primary">ブックマーク</RouterLink>
        <button type="button" @click="signOut">ログアウト</button>
      </template>
      <button v-else type="button" @click="signIn">Google でログイン</button>
    </template>
    <p v-if="error" role="alert">{{ error }}</p>
  </header>
  <main>
    <RouterView />
  </main>
</template>

<style scoped>
/* ローカルの画面だと一目で分かるように、ほかの部品では使わない黄色の背景にする。文字は、読めるように暗い色にする */
.env-label {
  padding: 1px 11px;
  color: var(--color-background);
  background: #fbbf24;
  border-radius: 999px;
  font-size: 0.875rem;
  font-weight: bold;
}

.site-name {
  font-weight: bold;
  text-decoration: none;
}
</style>
