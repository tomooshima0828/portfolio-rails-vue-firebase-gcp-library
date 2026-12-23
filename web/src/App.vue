<script setup lang="ts">
import { shallowRef } from 'vue'
import { useRouter } from 'vue-router'

import { useAuthStore } from '@/stores/auth'

// Vite の開発サーバーでは true、npm run build で作ったもの(本番)では false
const isDevelopment = import.meta.env.DEV

const authStore = useAuthStore()
const router = useRouter()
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
        <RouterLink to="/bookmarks">ブックマーク</RouterLink>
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
/* ローカルの画面だと一目で分かるように、ほかで使わない黄色の枠と文字にする */
.env-label {
  padding: 0 10px;
  color: #fbbf24;
  border: 1px solid #fbbf24;
  border-radius: 999px;
  font-size: 0.75rem;
}

/* 今開いている画面へのリンクを、太字にし、下線と、ホバーしたときの指の形のカーソルをなくす。
   class は、URL が行き先と一致したときに RouterLink が自動で付ける */
.router-link-exact-active {
  font-weight: bold;
  text-decoration: none;
  cursor: default;
}

/* サービス名は、一覧画面でも押せる見た目のままにする。絞り込んだ一覧(/?q=語 など)から、絞り込みのない一覧に戻るために使う。
   上の .router-link-exact-active の cursor を上書きするので、その後に書く */
.site-name {
  font-weight: bold;
  text-decoration: none;
  cursor: pointer;
}
</style>
