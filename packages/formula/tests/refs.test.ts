import { describe, expect, it } from 'vitest'
import { createRefContext, shrinkDeleted, storedRefs, toA1, toStored } from '../src/index.ts'

const doc = () => ({
  sheets: [
    { id: 's1', name: 'Sheet1', rows: ['r1', 'r2', 'r3', 'r4'], cols: ['c1', 'c2', 'c3'] },
    { id: 's2', name: 'My Sheet', rows: ['q1', 'q2'], cols: ['k1', 'k2'] },
  ],
})

describe('toStored and toA1', () => {
  it('stores refs by row and column ID, with $ flags and the sheet ID', () => {
    const ctx = createRefContext(doc())
    expect(toStored('=A1+$B$2', 's1', ctx)).toBe('={{c1,r1}}+{{$c2,$r2}}')
    expect(toStored("=SUM('My Sheet'!A1:B2)", 's1', ctx)).toBe('=SUM({{s2!k1,q1:k2,q2}})')
    expect(toStored('=SUM(B:C)+SUM($2:3)', 's1', ctx)).toBe('=SUM({{c2,:c3,}})+SUM({{,$r2:,r3}})')
  })

  it('leaves strings, names and functions as they are', () => {
    const ctx = createRefContext(doc())
    expect(toStored('=LOG10(A1)&"A1"&Tax', 's1', ctx)).toBe('=LOG10({{c1,r1}})&"A1"&Tax')
  })

  it('prints the stored form back to the same A1 text', () => {
    const ctx = createRefContext(doc())
    for (const formula of ['=A1+$B$2', "=SUM('My Sheet'!A1:B2)", '=SUM(B:C)+SUM($2:3)']) {
      expect(toA1(toStored(formula, 's1', ctx), 's1', ctx)).toBe(formula)
    }
  })

  it('keeps a ref on its cell when a row is inserted above it', () => {
    const d = doc()
    const stored = toStored('=B2*2', 's1', createRefContext(d))
    d.sheets[0]!.rows.splice(0, 0, 'new')
    expect(toA1(stored, 's1', createRefContext(d))).toBe('=B3*2')
  })

  it('keeps a cross-sheet ref valid when the sheet gets a new name', () => {
    const d = doc()
    const stored = toStored("='My Sheet'!A1", 's1', createRefContext(d))
    d.sheets[1]!.name = 'Data'
    expect(toA1(stored, 's1', createRefContext(d))).toBe('=Data!A1')
  })

  it('prints #REF! for a ref to a deleted row', () => {
    const d = doc()
    const stored = toStored('=B2+1', 's1', createRefContext(d))
    d.sheets[0]!.rows.splice(1, 1)
    expect(toA1(stored, 's1', createRefContext(d))).toBe('=#REF!+1')
  })

  it('gives #REF! for a ref outside the sheet', () => {
    expect(toStored('=Z99', 's1', createRefContext(doc()))).toBe('=#REF!')
  })

  it('lists the refs in a stored formula', () => {
    const ctx = createRefContext(doc())
    expect(storedRefs(toStored('=A1+My_Name+Sheet1!B2:C3', 's1', ctx))).toEqual([
      { start: { col: 'c1', row: 'r1', colAbs: false, rowAbs: false } },
      {
        sheet: 's1',
        start: { col: 'c2', row: 'r2', colAbs: false, rowAbs: false },
        end: { col: 'c3', row: 'r3', colAbs: false, rowAbs: false },
      },
    ])
  })
})

describe('shrinkDeleted', () => {
  it('moves a range end that a delete removes, as Excel does', () => {
    const d = doc()
    const ctx = createRefContext(d)
    const stored = toStored('=SUM(A1:A4)+SUM(A2:A3)+A4', 's1', ctx)
    const shrunk = shrinkDeleted(stored, 's1', ctx, { sheet: 's1', rows: ['r4', 'r2', 'r3'] })
    d.sheets[0]!.rows = ['r1']
    expect(toA1(shrunk, 's1', createRefContext(d))).toBe('=SUM(A1:A1)+SUM(#REF!)+#REF!')
  })
})
