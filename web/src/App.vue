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
/* ローカルの画面だと一目で分かるように、目立つ色にする */
.env-label {
  background: yellow;
}

/* 今開いている画面へのリンクを、太字にし、下線と、ホバーしたときの指の形のカーソルをなくす。
   class は、URL が行き先と一致したときに RouterLink が自動で付ける */
.router-link-exact-active {
  font-weight: bold;
  text-decoration: none;
  cursor: default;
}
</style>
