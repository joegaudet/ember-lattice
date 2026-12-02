import { describe, expect, it } from 'vitest'
import { parseTsv } from '../src/tsv.ts'

describe('parseTsv', () => {
  it('splits rows on line ends and cells on tabs, and drops the last line end', () => {
    expect(parseTsv('a\tb\r\nc\td\n')).toEqual([
      ['a', 'b'],
      ['c', 'd'],
    ])
    expect(parseTsv('one')).toEqual([['one']])
    expect(parseTsv('')).toEqual([])
  })

  it('reads quoted cells with tabs, line ends and doubled quotes', () => {
    expect(parseTsv('"a\tb"\t"say ""hi"""\n"two\nlines"\tx')).toEqual([
      ['a\tb', 'say "hi"'],
      ['two\nlines', 'x'],
    ])
  })
})
