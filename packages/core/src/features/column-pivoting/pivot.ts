// Lattice: the client pivot (ADR 0019). Not ported. It follows `evaluate()` in
// `@ember-lattice/protocol`, so a client pivot and a server pivot give the same result.
import type {
  ColumnPivotingState,
  PivotColumn,
  PivotColumnDef,
  PivotResult,
  PivotRow,
  PivotValue,
} from './columnPivotingFeature.types.ts'

/** The part of an engine row that the pivot reads. */
export interface PivotSourceRow {
  getValue(columnId: string): unknown
}

/** The protocol `GROUP_COUNT_KEY`. */
const COUNT_KEY = '$count'

/** A missing value is `null`, as in the protocol. */
const cell = (row: PivotSourceRow, column: string): unknown => row.getValue(column) ?? null

/** The protocol order: numbers, booleans and dates by value; other values by UTF-16 code unit. */
function compareValues(a: unknown, b: unknown): number {
  if (a instanceof Date && b instanceof Date) return Math.sign(a.getTime() - b.getTime())
  if (typeof a === 'number' && typeof b === 'number') return Math.sign(a - b)
  if (typeof a === 'boolean' && typeof b === 'boolean') return Number(a) - Number(b)
  const sa = String(a)
  const sb = String(b)
  return sa < sb ? -1 : sa > sb ? 1 : 0
}

/** Ascending, nulls last. */
function compareKeys(a: readonly unknown[], b: readonly unknown[]): number {
  for (let i = 0; i < a.length; i++) {
    const x = a[i] ?? null
    const y = b[i] ?? null
    if (x === null && y === null) continue
    if (x === null || y === null) return x === null ? 1 : -1
    const c = compareValues(x, y)
    if (c !== 0) return c
  }
  return 0
}

const keyId = (keys: readonly unknown[]) =>
  JSON.stringify(keys, (_k, v: unknown) => (typeof v === 'bigint' ? `${v}n` : v))

/** Distinct key tuples of `columns`, in first-seen order, with the rows of each. */
function groupRows<R extends PivotSourceRow>(rows: readonly R[], columns: readonly string[]) {
  const map = new Map<string, { keys: unknown[]; rows: R[] }>()
  for (const row of rows) {
    const keys = columns.map(c => cell(row, c))
    const id = keyId(keys)
    let g = map.get(id)
    if (!g) map.set(id, (g = { keys, rows: [] }))
    g.rows.push(row)
  }
  return map
}

export const valueKey = (v: PivotValue) => v.as ?? `${v.fn}(${v.column})`

/** The protocol aggregate: `count` counts values that are not null; `sum` and `avg` skip null. */
export function aggregate(v: PivotValue, rows: readonly PivotSourceRow[]): unknown {
  if (v.fn === 'first') return rows.length ? cell(rows[0]!, v.column) : null
  if (v.fn === 'last') return rows.length ? cell(rows[rows.length - 1]!, v.column) : null
  const values = rows.map(r => cell(r, v.column)).filter(x => x !== null)
  if (v.fn === 'count') return values.length
  if (values.length === 0) return null
  if (v.fn === 'sum' || v.fn === 'avg') {
    const sum = values.reduce<number>((s, x) => s + (x as number), 0)
    return v.fn === 'sum' ? sum : sum / values.length
  }
  const sign = v.fn === 'min' ? -1 : 1
  return values.reduce((best, x) => (compareValues(x, best) * sign > 0 ? x : best))
}

const fraction = (value: unknown, total: unknown) =>
  typeof value === 'number' && typeof total === 'number' && total !== 0 ? value / total : null

/** Header groups: one level for each `by` column, then a leaf column for each value. */
function headerTree(combos: readonly unknown[][], state: ColumnPivotingState): PivotColumnDef[] {
  const roots: PivotColumnDef[] = []
  for (const keys of combos) {
    let level = roots
    for (let i = 0; i < keys.length; i++) {
      const id = keyId(keys.slice(0, i + 1))
      let node = level.find(n => n.id === id)
      if (!node) level.push((node = { id, header: String(keys[i] ?? '(blank)'), columns: [] }))
      level = node.columns!
    }
    for (const v of state.values) {
      const field = keyId([...keys, valueKey(v)])
      level.push({ id: field, header: valueKey(v), accessorFn: row => row[field] })
    }
  }
  return roots
}

/**
 * Pivots `rows` (the leaf rows in row model order). `grouping` gives the group levels: the result
 * rows are the first level, and each deeper level is in `subRows`. With no grouping, the result
 * is one row over all rows.
 */
export function pivotRows(
  rows: readonly PivotSourceRow[],
  grouping: readonly string[],
  state: ColumnPivotingState,
): PivotResult {
  const combos = [...groupRows(rows, state.by).values()].map(g => g.keys).sort(compareKeys)
  const columns: PivotColumn[] = combos.flatMap(keys =>
    state.values.map(v => ({
      field: keyId([...keys, valueKey(v)]),
      keys,
      value: valueKey(v),
    })),
  )

  const rawCells = (rs: readonly PivotSourceRow[]): PivotRow => {
    const byCombo = groupRows(rs, state.by)
    const out: PivotRow = {}
    for (const keys of combos) {
      const sub = byCombo.get(keyId(keys))?.rows ?? []
      for (const v of state.values) out[keyId([...keys, valueKey(v)])] = aggregate(v, sub)
    }
    return out
  }
  const total = rawCells(rows)
  const grand = state.values.map(v => (v.showAs ? aggregate(v, rows) : null))

  const cells = (rs: readonly PivotSourceRow[]): PivotRow => {
    const out = rawCells(rs)
    state.values.forEach((v, i) => {
      if (!v.showAs) return
      const rowTotal = v.showAs === 'percentOfRowTotal' ? aggregate(v, rs) : undefined
      for (const keys of combos) {
        const field = keyId([...keys, valueKey(v)])
        const denominator =
          v.showAs === 'percentOfGrandTotal'
            ? grand[i]
            : v.showAs === 'percentOfRowTotal'
              ? rowTotal
              : total[field]
        out[field] = fraction(out[field], denominator)
      }
    })
    return out
  }

  const level = (rs: readonly PivotSourceRow[], depth: number): PivotRow[] => {
    const col = grouping[depth]!
    return [...groupRows(rs, [col]).values()]
      .sort((a, b) => compareKeys(a.keys, b.keys))
      .map(g => {
        const row: PivotRow = { [col]: g.keys[0], [COUNT_KEY]: g.rows.length, ...cells(g.rows) }
        if (depth + 1 < grouping.length) row['subRows'] = level(g.rows, depth + 1)
        return row
      })
  }

  return {
    columns,
    rows: grouping.length ? level(rows, 0) : [{ [COUNT_KEY]: rows.length, ...cells(rows) }],
    columnDefs: headerTree(combos, state),
    total,
  }
}
