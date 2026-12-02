import { isArray, isBoolean, isNull, isNumber, isString } from '@sindresorhus/is'
import { LIMITS } from './limits'
import { aggregateKey, parseRowsRequest } from './parse'
import {
  GROUP_COUNT_KEY,
  TREE_PATH_SEPARATOR,
  type Aggregate,
  type AllowList,
  type ColumnSchema,
  type ColumnType,
  type FilterNode,
  type GroupKey,
  type PivotColumn,
  type ProtocolIssue,
  type Row,
  type RowsRequest,
  type RowsResponse,
  type Scalar,
  type SortItem,
} from './types'

/**
 * `evaluate` throws this when the request fails `parseRowsRequest`, the cursor is bad, or the scope
 * has more distinct pivot values than `LIMITS.maxPivotValues`.
 */
export class ProtocolValidationError extends Error {
  constructor(readonly errors: ProtocolIssue[]) {
    super(errors.map(e => `${e.path}: ${e.code}: ${e.message}`).join('; '))
    this.name = 'ProtocolValidationError'
  }
}

type Value = unknown
type Tri = boolean | null

/** A missing field is null. */
function cell(row: Row, column: string): Value {
  return Object.hasOwn(row, column) ? (row[column] ?? null) : null
}

function dateMs(v: string): number {
  // A date-time without a zone is UTC.
  return Date.parse(/T[^Z+-]*$/.test(v) ? `${v}Z` : v)
}

/** Compare two non-null values of one column type. Strings compare by UTF-16 code unit (binary collation). */
function compareValues(a: Value, b: Value, type: ColumnType): number {
  if (type === 'date' && isString(a) && isString(b)) return Math.sign(dateMs(a) - dateMs(b))
  if (isNumber(a) && isNumber(b)) return Math.sign(a - b)
  if (isBoolean(a) && isBoolean(b)) return Number(a) - Number(b)
  const sa = String(a)
  const sb = String(b)
  return sa < sb ? -1 : sa > sb ? 1 : 0
}

interface SortKey {
  type: ColumnType
  dir: 'asc' | 'desc'
  nulls: 'first' | 'last'
}

/** Nulls go first or last in both directions; `dir` does not flip them. */
function compareTuples(a: Value[], b: Value[], keys: SortKey[]): number {
  for (let i = 0; i < keys.length; i++) {
    const k = keys[i]!
    const x = a[i] ?? null
    const y = b[i] ?? null
    if (x === null && y === null) continue
    if (x === null || y === null) return (x === null) === (k.nulls === 'first') ? -1 : 1
    const c = compareValues(x, y, k.type)
    if (c !== 0) return k.dir === 'asc' ? c : -c
  }
  return 0
}

/** SQL three-valued logic: a comparison with null is unknown (`null`), and only `true` keeps a row. */
function test(node: FilterNode, row: Row, cols: Map<string, ColumnSchema>): Tri {
  switch (node.op) {
    case 'and': {
      let r: Tri = true
      for (const n of node.nodes) {
        const t = test(n, row, cols)
        if (t === false) return false
        if (t === null) r = null
      }
      return r
    }
    case 'or': {
      let r: Tri = false
      for (const n of node.nodes) {
        const t = test(n, row, cols)
        if (t === true) return true
        if (t === null) r = null
      }
      return r
    }
    case 'not': {
      const t = test(node.node, row, cols)
      return t === null ? null : !t
    }
  }
  const v = cell(row, node.column)
  const blank = v === null || v === ''
  if (node.op === 'blank') return blank
  if (node.op === 'notBlank') return !blank
  if (v === null) return null
  const type = cols.get(node.column)?.type ?? 'string'
  const cmp = (x: Value) => compareValues(v, x, type)
  const lower = String(v).toLowerCase()
  switch (node.op) {
    case 'eq':
      return cmp(node.value) === 0
    case 'ne':
      return cmp(node.value) !== 0
    case 'lt':
      return cmp(node.value) < 0
    case 'lte':
      return cmp(node.value) <= 0
    case 'gt':
      return cmp(node.value) > 0
    case 'gte':
      return cmp(node.value) >= 0
    case 'in':
      return node.value.some(x => cmp(x) === 0)
    case 'notIn':
      return !node.value.some(x => cmp(x) === 0)
    case 'contains':
      return lower.includes(String(node.value).toLowerCase())
    case 'startsWith':
      return lower.startsWith(String(node.value).toLowerCase())
    case 'endsWith':
      return lower.endsWith(String(node.value).toLowerCase())
    case 'between':
      return cmp(node.value[0]) >= 0 && cmp(node.value[1]) <= 0
    case 'inRange':
      return cmp(node.value[0]) >= 0 && cmp(node.value[1]) < 0
  }
}

const columnMaps = new WeakMap<AllowList, Map<string, ColumnSchema>>()

/**
 * True when the filter tree keeps the row: the row test of `evaluate`, with SQL three-valued
 * logic. The allow-list gives the column types. Call `parseRowsRequest` first for input you do not
 * trust. A column that is not in the allow-list compares as a string.
 */
export function matchesFilter(node: FilterNode, row: Row, allowList: AllowList): boolean {
  let cols = columnMaps.get(allowList)
  if (!cols) {
    cols = new Map(allowList.map(c => [c.name, c]))
    columnMaps.set(allowList, cols)
  }
  return test(node, row, cols) === true
}

function aggregate(a: Aggregate, rows: Row[], type: ColumnType): Value {
  if (a.fn === 'first') return rows.length ? cell(rows[0]!, a.column) : null
  if (a.fn === 'last') return rows.length ? cell(rows[rows.length - 1]!, a.column) : null
  const values = rows.map(r => cell(r, a.column)).filter(v => v !== null)
  if (a.fn === 'count') return values.length
  if (values.length === 0) return null
  if (a.fn === 'sum' || a.fn === 'avg') {
    const sum = values.reduce<number>((s, v) => s + (v as number), 0)
    return a.fn === 'sum' ? sum : sum / values.length
  }
  const sign = a.fn === 'min' ? -1 : 1
  return values.reduce((best, v) => (compareValues(v, best, type) * sign > 0 ? v : best))
}

/** Distinct values of `columns` in `rows`, in first-seen order, with the rows of each. */
function groupRows(rows: Row[], columns: string[]): { keys: GroupKey[]; rows: Row[] }[] {
  const map = new Map<string, { keys: GroupKey[]; rows: Row[] }>()
  for (const row of rows) {
    const keys = columns.map(c => cell(row, c) as GroupKey)
    const id = JSON.stringify(keys)
    let g = map.get(id)
    if (!g) map.set(id, (g = { keys, rows: [] }))
    g.rows.push(row)
  }
  return [...map.values()]
}

function sameKey(a: Value, b: Value, type: ColumnType): boolean {
  return a === null || b === null ? a === b : compareValues(a, b, type) === 0
}

/**
 * The reference implementation of the Lattice protocol over rows in memory. It is the executable
 * spec: the conformance suite comes from it, and every server must give the same response.
 * It validates the request first, and throws `ProtocolValidationError` when the request is bad.
 */
export function evaluate(
  request: RowsRequest,
  rows: readonly Row[],
  allowList: AllowList,
): RowsResponse {
  const parsed = parseRowsRequest(request, allowList)
  if (!parsed.ok) throw new ProtocolValidationError(parsed.errors)
  const req = parsed.value
  const cols = new Map(allowList.map(c => [c.name, c]))
  const type = (c: string) => cols.get(c)!.type
  const keyCol = allowList.find(c => c.key === true)?.name

  // 1. Filter, quick search, and the group keys: the scope of the request.
  const search = req.search?.toLowerCase()
  const searchCols = allowList
    .filter(c => c.search === true && c.type === 'string')
    .map(c => c.name)
  const { by, keys } = req.group
  const matches = (row: Row) =>
    (req.filter === null || matchesFilter(req.filter, row, allowList)) &&
    (!search || searchCols.some(c => isString(row[c]) && row[c].toLowerCase().includes(search)))
  const tree = req.tree && treeLevel(req.tree.keys, rows, allowList)
  let scope = rows.filter(
    row =>
      matches(row) &&
      keys.every((k, i) => sameKey(cell(row, by[i]!), k, type(by[i]!))) &&
      (!tree || tree.inLevel(row)),
  )

  // 2. Sort the leaf rows: the request sort, then the key. `first` and `last` use this order.
  const leafSort: SortItem[] = [...req.sort]
  if (keyCol) leafSort.push({ column: keyCol, dir: 'asc' })
  const leafKeys = leafSort.map(s => ({
    type: type(s.column),
    dir: s.dir,
    nulls: s.nulls ?? 'last',
  }))
  const leafTuple = (r: Row) => leafSort.map(s => cell(r, s.column))
  scope = scope
    .map(row => ({ row, t: leafTuple(row) }))
    .sort((a, b) => compareTuples(a.t, b.t, leafKeys))
    .map(x => x.row)

  const aggs = (rs: Row[], list: Aggregate[]) =>
    list.map(a => [aggregateKey(a), aggregate(a, rs, type(a.column))] as [string, Value])

  // 3. Pivot columns: every pivot key in the scope, sorted ascending, nulls last.
  let pivotColumns: PivotColumn[] | undefined
  let pivotCells: (rs: Row[]) => [string, Value][] = () => []
  if (req.pivot) {
    const pivot = req.pivot
    const pkeys = pivot.by.map(c => ({
      type: type(c),
      dir: 'asc' as const,
      nulls: 'last' as const,
    }))
    const combos = groupRows(scope, pivot.by)
      .map(g => g.keys)
      .sort((a, b) => compareTuples(a, b, pkeys))
    if (combos.length > LIMITS.maxPivotValues) {
      const message = `${combos.length} distinct pivot values; at most ${LIMITS.maxPivotValues}`
      throw new ProtocolValidationError([{ path: 'pivot', code: 'pivot_too_wide', message }])
    }
    pivotColumns = combos.flatMap(k =>
      pivot.values.map(v => ({
        field: JSON.stringify([...k, aggregateKey(v)]),
        keys: k,
        value: aggregateKey(v),
      })),
    )
    pivotCells = rs =>
      combos.flatMap(k => {
        const sub = rs.filter(r => pivot.by.every((c, i) => sameKey(cell(r, c), k[i], type(c))))
        return pivot.values.map(
          v =>
            [JSON.stringify([...k, aggregateKey(v)]), aggregate(v, sub, type(v.column))] as [
              string,
              Value,
            ],
        )
      })
  }

  // 4. The rows of the level: group rows, one pivot row, or leaf rows. Object.fromEntries never calls a
  // `__proto__` setter, so a data value cannot change a prototype.
  let out: Row[]
  let project = (r: Row) => r
  let tuple: (r: Row) => Value[]
  let outKeys: SortKey[]
  if (keys.length < by.length) {
    const col = by[keys.length]!
    const s = req.sort.find(x => x.column === col)
    outKeys = [{ type: type(col), dir: s?.dir ?? 'asc', nulls: s?.nulls ?? 'last' }]
    tuple = r => [r[col]]
    out = groupRows(scope, [col])
      .map(g =>
        Object.fromEntries([
          [col, g.keys[0]],
          ...aggs(g.rows, req.aggregate),
          [GROUP_COUNT_KEY, g.rows.length],
          ...pivotCells(g.rows),
        ]),
      )
      .sort((a, b) => compareTuples(tuple(a), tuple(b), outKeys))
  } else if (req.pivot) {
    outKeys = []
    tuple = () => []
    out = [
      Object.fromEntries([
        ...aggs(scope, req.aggregate),
        [GROUP_COUNT_KEY, scope.length],
        ...pivotCells(scope),
      ]),
    ]
  } else {
    const names = req.columns
      ? [...new Set([...(keyCol ? [keyCol] : []), ...req.columns])]
      : allowList.map(c => c.name)
    outKeys = leafKeys
    tuple = leafTuple
    // Project only the page: the cursor needs the sort values of the full row.
    out = scope
    const children = tree && tree.childCounts(rows.filter(matches))
    project = r =>
      Object.fromEntries([
        ...names.map(n => [n, cell(r, n)]),
        ...(children ? [[GROUP_COUNT_KEY, children(r)]] : []),
      ])
  }

  // 5. Page.
  const res: RowsResponse = { rows: [] }
  const range = req.range
  let from: number
  let to: number
  if ('start' in range) {
    from = Math.min(range.start, out.length)
    to = Math.min(range.end, out.length)
  } else {
    const cursor = range.after ?? range.before
    const at =
      cursor === undefined
        ? undefined
        : decodeCursor(cursor, outKeys.length, range.after ? 'after' : 'before')
    if (at === undefined) [from, to] = [0, Math.min(range.limit, out.length)]
    else if (range.after !== undefined) {
      from = out.findIndex(r => compareTuples(tuple(r), at, outKeys) > 0)
      if (from < 0) from = out.length
      to = Math.min(from + range.limit, out.length)
    } else {
      to = out.findIndex(r => compareTuples(tuple(r), at, outKeys) >= 0)
      if (to < 0) to = out.length
      from = Math.max(0, to - range.limit)
    }
    const c: { next?: string; prev?: string } = {}
    if (to < out.length && to > from) c.next = JSON.stringify(tuple(out[to - 1]!))
    if (from > 0 && to > from) c.prev = JSON.stringify(tuple(out[from]!))
    res.cursor = c
  }
  res.rows = out.slice(from, to).map(project)
  if (req.count === true || to >= out.length) res.count = out.length
  if (pivotColumns) res.pivotColumns = pivotColumns
  if (req.aggregate.length > 0) res.total = Object.fromEntries(aggs(scope, req.aggregate))
  return res
}

/**
 * Tree data. A parent column: the level is the rows whose parent is the last key, when each key is
 * a child of the key before it (the first key is a root). A path column: the level is the rows
 * whose path is the keys joined with `TREE_PATH_SEPARATOR`. `childCounts` counts the children of
 * each row of the level in the given rows.
 */
function treeLevel(keys: Scalar[], rows: readonly Row[], allowList: AllowList) {
  const key = allowList.find(c => c.key === true)!
  const parent = allowList.find(c => c.parent === true)
  const same = (a: Value, b: Value) => sameKey(a, b, key.type)
  if (parent) {
    const last = keys.length ? keys[keys.length - 1]! : null
    // The chain reads every row of the table: the filter does not apply to the ancestors.
    const chain = keys.every((k, i) =>
      rows.some(
        r => same(cell(r, key.name), k) && same(cell(r, parent.name), i ? keys[i - 1]! : null),
      ),
    )
    return {
      inLevel: (row: Row) => chain && same(cell(row, parent.name), last),
      childCounts: (matched: Row[]) => (row: Row) =>
        matched.filter(c => same(cell(c, parent.name), cell(row, key.name))).length,
    }
  }
  const path = allowList.find(c => c.path === true)!.name
  const prefix = keys.map(k => `${String(k)}${TREE_PATH_SEPARATOR}`).join('')
  return {
    inLevel: (row: Row) => cell(row, path) === prefix.slice(0, -1),
    childCounts: (matched: Row[]) => (row: Row) =>
      matched.filter(c => cell(c, path) === `${prefix}${String(cell(row, key.name))}`).length,
  }
}

/** The reference cursor is the JSON tuple of the sort values of a row. Other servers may use any format. */
function decodeCursor(cursor: string, length: number, k: 'after' | 'before'): Value[] {
  const bad = () =>
    new ProtocolValidationError([{ path: `range.${k}`, code: 'bad_cursor', message: 'bad cursor' }])
  let v: unknown
  try {
    v = JSON.parse(cursor)
  } catch {
    throw bad()
  }
  if (
    !isArray(v) ||
    v.length !== length ||
    !v.every(x => isNull(x) || isString(x) || isNumber(x) || isBoolean(x))
  ) {
    throw bad()
  }
  return v
}
