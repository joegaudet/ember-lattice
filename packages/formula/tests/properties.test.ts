// Property tests: parse and print round trips, and A1 to ID conversion under random inserts
// and deletes. The oracle shifts the A1 indices with Excel's rules, apart from the IDs.
import fc from 'fast-check'
import { describe, expect, it } from 'vitest'
import {
  createRefContext,
  fromR1C1,
  parseA1,
  printA1,
  scanFormula,
  shrinkDeleted,
  toA1,
  toR1C1,
  toStored,
} from '../src/index.ts'
import type { A1Ref } from '../src/index.ts'

const ROWS = 30
const COLS = 12

const part = (rows: number, cols: number) =>
  fc.record({
    row: fc.integer({ min: 0, max: rows - 1 }),
    col: fc.integer({ min: 0, max: cols - 1 }),
    rowAbs: fc.boolean(),
    colAbs: fc.boolean(),
  })

const cellRef = (rows: number, cols: number): fc.Arbitrary<A1Ref> =>
  fc.oneof(
    part(rows, cols).map(start => ({ start })),
    fc.tuple(part(rows, cols), part(rows, cols)).map(([a, b]) => ({
      start: { ...a, row: Math.min(a.row, b.row), col: Math.min(a.col, b.col) },
      end: { ...b, row: Math.max(a.row, b.row), col: Math.max(a.col, b.col) },
    })),
  )

const anyRef: fc.Arbitrary<A1Ref> = fc.oneof(
  cellRef(1_048_576, 16_384),
  fc.record({ col: fc.nat(16_383), colAbs: fc.boolean(), rowAbs: fc.constant(false) }).map(p => ({
    start: p,
    end: { ...p, colAbs: !p.colAbs },
  })),
  fc
    .record({ row: fc.nat(1_048_575), rowAbs: fc.boolean(), colAbs: fc.constant(false) })
    .map(p => ({ start: p, end: p })),
)

const formulaOf = (refs: A1Ref[]) => '=' + refs.map(printA1).join('+"x"&')

describe('round trips', () => {
  it('printA1 then parseA1 gives the same ref', () => {
    fc.assert(
      fc.property(anyRef, ref => {
        expect(parseA1(printA1(ref))).toEqual(ref)
      }),
    )
  })

  it('A1 to R1C1 and back gives the same formula', () => {
    fc.assert(
      fc.property(
        fc.array(cellRef(ROWS, COLS), { minLength: 1, maxLength: 4 }),
        fc.integer({ min: 0, max: ROWS - 1 }),
        fc.integer({ min: 0, max: COLS - 1 }),
        (refs, row, col) => {
          const formula = formulaOf(refs)
          expect(fromR1C1(toR1C1(formula, { row, col }), { row, col })).toBe(formula)
        },
      ),
    )
  })
})

type Edit = { axis: 'rows' | 'cols'; kind: 'insert' | 'delete'; at: number; count: number }

const edit: fc.Arbitrary<Edit> = fc.record({
  axis: fc.constantFrom('rows' as const, 'cols' as const),
  kind: fc.constantFrom('insert' as const, 'delete' as const),
  at: fc.nat(40),
  count: fc.integer({ min: 1, max: 4 }),
})

// Excel's rules on plain indices. A deleted single cell is lost; a range end moves inward.
function shift(ref: A1Ref, e: Edit): A1Ref | undefined {
  const key = e.axis === 'rows' ? 'row' : 'col'
  const move = (i: number) => (e.kind === 'insert' ? (i >= e.at ? i + e.count : i) : i - e.count)
  const gone = (i: number) => e.kind === 'delete' && i >= e.at && i < e.at + e.count
  const after = (i: number) => (e.kind === 'insert' ? i >= e.at : i >= e.at + e.count)
  const at = (i: number) => (after(i) ? move(i) : i)
  const start = ref.start[key]!
  if (!ref.end) return gone(start) ? undefined : { start: { ...ref.start, [key]: at(start) } }
  const end = ref.end[key]!
  const s = gone(start) ? e.at : at(start)
  const t = gone(end) ? e.at - 1 : at(end)
  if (s > t) return undefined
  return { start: { ...ref.start, [key]: s }, end: { ...ref.end, [key]: t } }
}

describe('ID refs under random inserts and deletes', () => {
  it('print the same A1 as the shifted indices', () => {
    fc.assert(
      fc.property(
        fc.array(cellRef(ROWS, COLS), { minLength: 1, maxLength: 4 }),
        fc.array(edit, { maxLength: 6 }),
        (refs, edits) => {
          const sheet = {
            id: 's1',
            name: 'Sheet1',
            rows: Array.from({ length: ROWS }, (_, i) => `r${i}`),
            cols: Array.from({ length: COLS }, (_, i) => `c${i}`),
          }
          const doc = { sheets: [sheet] }
          let stored = toStored(formulaOf(refs), 's1', createRefContext(doc))
          let expected: (A1Ref | undefined)[] = refs
          let next = 0
          for (const e of edits) {
            const ids = sheet[e.axis]
            const at = Math.min(e.at, ids.length)
            const count = e.kind === 'delete' ? Math.min(e.count, ids.length - at) : e.count
            if (count === 0) continue
            const applied = { ...e, at, count }
            if (e.kind === 'insert') {
              ids.splice(at, 0, ...Array.from({ length: count }, () => `n${next++}`))
            } else {
              const deleted = ids.slice(at, at + count)
              stored = shrinkDeleted(stored, 's1', createRefContext(doc), {
                sheet: 's1',
                [e.axis]: deleted,
              })
              ids.splice(at, count)
            }
            expected = expected.map(ref => ref && shift(ref, applied))
          }
          const printed = toA1(stored, 's1', createRefContext(doc))
          expect(printed).toBe(
            '=' + expected.map(ref => (ref ? printA1(ref) : '#REF!')).join('+"x"&'),
          )
        },
      ),
    )
  })

  it('scanFormula tokens always join back to the input', () => {
    fc.assert(
      fc.property(fc.string(), text => {
        expect(
          scanFormula(text)
            .map(token => token.text)
            .join(''),
        ).toBe(text)
      }),
    )
  })
})
