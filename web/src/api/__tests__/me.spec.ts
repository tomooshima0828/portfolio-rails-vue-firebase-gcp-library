import { describe, it, expect, vi, beforeEach } from 'vitest'

import { apiFetch } from '@/api/client'
import { fetchMe } from '../me'

// apiFetch を偽物に差し替える。ID トークンを付ける処理は client.spec.ts で確かめている
vi.mock('@/api/client', () => ({ apiFetch: vi.fn() }))

// 「Rails が、ステータス status と本文 body のレスポンスを返した」場面を作る。
// 偽物の apiFetch が、呼ばれたときにこのレスポンスを返すようにする。
// 作るのはレスポンスだけで、Rails の処理(ID トークンの確認、会員を探すこと)は動かない。
// fetchMe から見えるのはレスポンスだけなので、これで足りる。Rails の処理は me_spec.rb(RSpec)で確認している
function respond(body: unknown, status: number) {
  vi.mocked(apiFetch).mockResolvedValue(new Response(JSON.stringify(body), { status }))
}

describe('fetchMe', () => {
  beforeEach(() => {
    vi.clearAllMocks()
  })

  it('GET /api/me が返した会員を返す', async () => {
    const me = { id: 1, firebase_uid: 'uid-1' }
    respond(me, 200)

    expect(await fetchMe()).toEqual(me)
    const [path, init = {}] = vi.mocked(apiFetch).mock.lastCall!
    expect(path).toBe('/api/me')
    expect(init.method ?? 'GET').toBe('GET')
  })

  it('失敗した場合(401 など)、エラーを投げる', async () => {
    respond({ error: 'unauthorized' }, 401)

    await expect(fetchMe()).rejects.toThrow()
  })
})
