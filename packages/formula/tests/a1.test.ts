import { describe, expect, it } from 'vitest'
import {
  columnIndex,
  columnLabel,
  formulaNames,
  parseA1,
  printA1,
  scanFormula,
} from '../src/index.ts'

describe('column labels', () => {
  it('converts between a 0-based index and letters', () => {
    expect(columnLabel(0)).toBe('A')
    expect(columnLabel(25)).toBe('Z')
    expect(columnLabel(26)).toBe('AA')
    expect(columnLabel(16383)).toBe('XFD')
    expect(columnIndex('A')).toBe(0)
    expect(columnIndex('aa')).toBe(26)
    expect(columnIndex('XFD')).toBe(16383)
  })

  it('gives -1 after the last Excel column', () => {
    expect(columnIndex('XFE')).toBe(-1)
    expect(columnIndex('ABCD')).toBe(-1)
  })
})

describe('parseA1 and printA1', () => {
  it('parses a cell with $ flags', () => {
    expect(parseA1('$B$3')).toEqual({
      start: { col: 1, row: 2, colAbs: true, rowAbs: true },
    })
    expect(parseA1('c10')).toEqual({ start: { col: 2, row: 9, colAbs: false, rowAbs: false } })
  })

  it('parses a range, a cross-sheet ref and a quoted sheet name', () => {
    expect(printA1(parseA1('A1:$C$9')!)).toBe('A1:$C$9')
    expect(parseA1('Sheet2!A1')?.sheet).toBe('Sheet2')
    expect(parseA1("'My ''Q'' Sheet'!B2")?.sheet).toBe("My 'Q' Sheet")
    expect(printA1(parseA1("'My ''Q'' Sheet'!B2")!)).toBe("'My ''Q'' Sheet'!B2")
  })

  it('parses whole columns and whole rows', () => {
    expect(printA1(parseA1('a:$c')!)).toBe('A:$C')
    expect(printA1(parseA1('$1:3')!)).toBe('$1:3')
    expect(parseA1('A:A')?.start).toEqual({ col: 0, colAbs: false, rowAbs: false })
  })

  it('rejects text that is not a ref', () => {
    for (const text of ['ABCD1', 'A0', 'A1048577', 'TRUE', 'R2C3', 'A1:B', '1', 'Tax']) {
      expect(parseA1(text), text).toBeUndefined()
    }
  })
})

describe('scanFormula', () => {
  const refs = (formula: string) =>
    scanFormula(formula)
      .filter(token => token.kind === 'ref')
      .map(token => token.text)

  it('finds refs and leaves functions, names, strings and booleans', () => {
    expect(refs('=SUM(A1:B2)+LOG10(C3)*Tax+"D4"&TRUE')).toEqual(['A1:B2', 'C3'])
  })

  it('finds cross-sheet refs, quoted sheets, whole columns and rows', () => {
    expect(refs("=Sheet2!A1+'My Sheet'!$B$2+SUM(A:A)+SUM(2:3)")).toEqual([
      'Sheet2!A1',
      "'My Sheet'!$B$2",
      'A:A',
      '2:3',
    ])
  })

  it('does not take a name that looks like R1C1, a long name or a table column', () => {
    expect(refs('=R2C3+ABCD1+Table1[Col]+A1.5')).toEqual([])
  })

  it('keeps the text of every token, so the tokens join back to the formula', () => {
    const formula = '=IF(A1>0,"a""b",\'S 2\'!C3)'
    expect(
      scanFormula(formula)
        .map(token => token.text)
        .join(''),
    ).toBe(formula)
  })
})

describe('formulaNames', () => {
  it('lists the names in a formula, not functions, refs, booleans or strings', () => {
    expect(formulaNames('=Tax*A1+SUM(Sales_2026)+TRUE+"Fee"+LET(x,1,x)+tax')).toEqual([
      'Tax',
      'Sales_2026',
      'x',
    ])
  })
})
