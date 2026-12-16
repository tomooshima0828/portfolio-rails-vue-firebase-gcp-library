// タグの欄の文字列を、「,」「、」「,」で区切り、前後の空白を取り、空のものを除いた配列にする。
// 小文字にそろえることと、重複を除くことは、Rails(Tag と Article)が行う
export function parseTagNames(input: string): string[] {
  return input
    .split(/[,、,]/)
    .map((name) => name.trim())
    .filter((name) => name !== '')
}
