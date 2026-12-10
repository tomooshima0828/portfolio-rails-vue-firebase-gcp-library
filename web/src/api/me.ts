import { apiFetch } from '@/api/client'

// GET /api/me が返す、ログインしている会員。Rails の MeController#show に合わせる
export type Me = {
  id: number
  firebase_uid: string
}

// ログインしている会員を取る。記事の member_id と id を比べて、自分の記事かどうかを判断するために使う
export async function fetchMe(): Promise<Me> {
  const response = await apiFetch('/api/me')
  if (!response.ok) {
    throw new Error(`ログインしている会員を取得できませんでした(${response.status})`)
  }
  return (await response.json()) as Me
}
