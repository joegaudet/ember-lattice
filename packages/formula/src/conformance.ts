// The shared formula conformance suite. Each engine adapter runs the same cases, so all
// adapters give the same results (plan 8.3). Cases are in A1 for the reader; the runner
// converts them to the stored ID form.
import is from '@sindresorhus/is'
import { parseA1 } from './a1'
import { createRefContext, toStored } from './refs'
import type { CellChange, CellData, CellValue, FormulaEngine, SheetDoc, SheetOp } from './types'

type Input = number | string | boolean
/** A1 address (`B2` or `Other!B2`) to an input. A string that starts with `=` is a formula. */
type Cells = Record<string, Input>

export interface ConformanceCase {
  name: string
  /** Sheet name to cells. The first sheet is the current sheet. */
  sheets: Record<string, Cells>
  names?: Record<string, string>
  expect: Record<string, CellValue>
  /** A second step: set these cells, then check `apply` gives these changes (and maybe more). */
  then?: { set: Cells; changes: Record<string, CellValue> }
}

export interface ConformanceFailure {
  name: string
  cell: string
  expected: CellValue | 'a change'
  actual: CellValue | undefined
}

const err = (error: string) => ({ error })

export const CONFORMANCE_CASES: ConformanceCase[] = [
  {
    name: 'arithmetic and precedence',
    sheets: { Sheet1: { A1: 2, A2: 3, B1: '=A1+A2*2', B2: '=-A1^2', B3: '=(A1+A2)/4' } },
    expect: { B1: 8, B2: 4, B3: 1.25 },
  },
  {
    name: 'aggregates',
    sheets: { Sheet1: { A1: 1, A2: 2, A3: 3, A4: 'x', B1: '=SUM(A1:A4)', B2: '=AVERAGE(A1:A3)' } },
    expect: { B1: 6, B2: 2 },
  },
  {
    name: 'counts and conditions',
    sheets: {
      Sheet1: { A1: 5, A2: 15, A3: 25, B1: '=COUNTIF(A1:A3,">10")', B2: '=SUMIF(A1:A3,">10")' },
    },
    expect: { B1: 2, B2: 40 },
  },
  {
    name: 'logic and text',
    sheets: {
      Sheet1: {
        A1: 'Lattice',
        B1: '=IF(LEN(A1)>5,UPPER(A1),"short")',
        B2: '=LEFT(A1,3)&"-"&RIGHT(A1,2)',
        B3: '=AND(TRUE,NOT(FALSE))',
        B4: '=TEXTJOIN(",",TRUE,"a","","b")',
      },
    },
    expect: { B1: 'LATTICE', B2: 'Lat-ce', B3: true, B4: 'a,b' },
  },
  {
    name: 'lookups',
    sheets: {
      Sheet1: {
        A1: 'a',
        A2: 'b',
        A3: 'c',
        B1: 10,
        B2: 20,
        B3: 30,
        C1: '=VLOOKUP("b",A1:B3,2,FALSE)',
        C2: '=XLOOKUP("c",A1:A3,B1:B3)',
        C3: '=INDEX(B1:B3,MATCH("a",A1:A3,0))',
      },
    },
    expect: { C1: 20, C2: 30, C3: 10 },
  },
  {
    name: 'dates are serial numbers',
    sheets: { Sheet1: { A1: '=DATE(2026,3,8)', A2: '=EDATE(A1,1)', A3: '=YEAR(A1)' } },
    expect: { A1: 46089, A2: 46120, A3: 2026 },
  },
  {
    name: 'errors',
    sheets: { Sheet1: { A1: '=1/0', A2: '=NOPE(1)', A3: '=IFERROR(A1,-1)', A4: '=NA()' } },
    expect: { A1: err('#DIV/0!'), A2: err('#NAME?'), A3: -1, A4: err('#N/A') },
  },
  {
    name: 'large and small numbers',
    sheets: { Sheet1: { A1: '=1E+300', A2: '=1E-300', A3: '=-1E+100', A4: '=2^40' } },
    expect: { A1: 1e300, A2: 1e-300, A3: -1e100, A4: 1099511627776 },
  },
  {
    name: 'cross-sheet refs and names',
    sheets: {
      Sheet1: { A1: '=Data!A1*Rate', A2: "='Q 2'!B2+1" },
      Data: { A1: 50 },
      'Q 2': { B2: 9 },
    },
    names: { Rate: 'Data!$A$1' },
    expect: { A1: 2500, A2: 10 },
  },
  {
    name: 'LET and LAMBDA names',
    sheets: { Sheet1: { A1: '=LET(x,4,x*x)', A2: '=DOUBLE(21)' } },
    names: { DOUBLE: 'LAMBDA(n,n*2)' },
    expect: { A1: 16, A2: 42 },
  },
  {
    name: 'a recalc reaches every dependent',
    sheets: {
      Sheet1: { A1: 1, A2: '=A1+1', A3: '=A2+1', B1: '=SUM(A1:A3)' },
      Other: { A1: '=Sheet1!A3*10' },
    },
    expect: { A3: 3, B1: 6, 'Other!A1': 30 },
    then: { set: { A1: 10 }, changes: { A1: 10, A2: 11, A3: 12, B1: 33, 'Other!A1': 120 } },
  },
]

const ROWS = 20
const COLS = 10

function address(key: string, first: string) {
  const ref = parseA1(key)
  if (!ref || ref.start.row === undefined || ref.start.col === undefined) {
    throw new Error(`Lattice conformance: "${key}" is not a cell`)
  }
  return { sheet: ref.sheet ?? first, row: ref.start.row, col: ref.start.col }
}

/** Builds the document of a case, with IDs `<sheet>r<n>` and `<sheet>c<n>`. */
export function conformanceDoc(c: ConformanceCase) {
  const names = Object.keys(c.sheets)
  const sid = (name: string) => `s${names.indexOf(name) + 1}`
  const axes = names.map(name => ({
    id: sid(name),
    name,
    rows: Array.from({ length: ROWS }, (_, i) => `${sid(name)}r${i + 1}`),
    cols: Array.from({ length: COLS }, (_, i) => `${sid(name)}c${i + 1}`),
  }))
  const ctx = createRefContext({ sheets: axes })
  const first = names[0]!
  const at = (key: string) => {
    const a = address(key, first)
    const axis = axes[names.indexOf(a.sheet)]!
    return { sheet: axis.id, row: axis.rows[a.row]!, col: axis.cols[a.col]! }
  }
  const cell = (sheet: string, input: Input): Omit<CellData, 'row' | 'col'> =>
    is.string(input) && input.startsWith('=')
      ? { formula: toStored(input, sheet, ctx) }
      : { value: input }
  const doc: SheetDoc = {
    sheets: axes.map((axis, i) => ({
      ...axis,
      cells: Object.entries(c.sheets[names[i]!]!).map(([key, input]) => {
        const { row, col } = at(`${quoteless(names[i]!)}!${key}`)
        return { row, col, ...cell(axis.id, input) }
      }),
    })),
    names: Object.entries(c.names ?? {}).map(([name, ref]) => ({
      name,
      ref: toStored(ref, sid(first), ctx),
    })),
  }
  const set = (cells: Cells): SheetOp[] =>
    Object.entries(cells).map(([key, input]) => {
      const pos = at(key)
      return { type: 'setCell', ...pos, ...cell(pos.sheet, input) }
    })
  return { doc, at, ctx, set, first: sid(first) }
}

const quoteless = (name: string) => `'${name.replace(/'/g, "''")}'`

/** Runs every case on a new engine from `create`. Gives the failures; empty means it passed. */
export async function runConformance(
  create: () => Promise<FormulaEngine>,
  cases: ConformanceCase[] = CONFORMANCE_CASES,
): Promise<ConformanceFailure[]> {
  const failures: ConformanceFailure[] = []
  const same = (a: CellValue | undefined, b: CellValue) =>
    JSON.stringify(a) === JSON.stringify(b) ||
    (is.number(a) && is.number(b) && Math.abs(a - b) <= Math.abs(b) * 1e-14)
  for (const c of cases) {
    const engine = await create()
    const { doc, at, set, first } = conformanceDoc(c)
    await engine.load(doc)
    for (const [key, expected] of Object.entries(c.expect)) {
      const { sheet, row, col } = at(key)
      const actual = await engine.evaluate(first, `={{${sheet}!${col},${row}}}`)
      if (!same(actual, expected)) failures.push({ name: c.name, cell: key, expected, actual })
    }
    if (c.then) {
      const changes: CellChange[] = await engine.apply(set(c.then.set))
      for (const [key, expected] of Object.entries(c.then.changes)) {
        const pos = at(key)
        const change = changes.find(
          ch => ch.sheet === pos.sheet && ch.row === pos.row && ch.col === pos.col,
        )
        if (!change || !same(change.value, expected)) {
          failures.push({ name: `${c.name} (then)`, cell: key, expected, actual: change?.value })
        }
      }
    }
    engine.dispose?.()
  }
  return failures
}
