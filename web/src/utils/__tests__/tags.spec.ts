import { describe, it, expect } from 'vitest'

import { parseTagNames } from '../tags'

describe('parseTagNames', () => {
  it('「,」「、」「,」で区切り、前後の空白を取る', () => {
    expect(parseTagNames('rails, vue、テスト')).toEqual(['rails', 'vue', 'テスト'])
  })

  it('入力が空なら、空の配列を返す', () => {
    expect(parseTagNames('')).toEqual([])
  })

  it('空白と区切りだけなら、空の配列を返す', () => {
    expect(parseTagNames(' , 、 ,')).toEqual([])
  })
})
