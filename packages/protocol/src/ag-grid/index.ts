import {
  isArray,
  isBoolean,
  isNull,
  isNumber,
  isPlainObject,
  isSafeInteger,
  isString,
  isUndefined,
} from '@sindresorhus/is'
import { LIMITS } from '../limits'
import { GROUP_COUNT_KEY } from '../types'
import type {
  Aggregate,
  AggregateFn,
  AllowList,
  ColumnType,
  FilterNode,
  RowsRequest,
  RowsResponse,
  Scalar,
} from '../types'
import type { IServerSideGetRowsRequest, LoadSuccessParams } from './types'

/** `fromAgGrid` throws this when the AG Grid request has no Lattice mapping, or is not well formed. */
export class AgGridTranslationError extends Error {
  constructor(message: string) {
    super(message)
    this.name = 'AgGridTranslationError'
  }
}

export interface FromAgGridOptions {
  /** The allow-list. With it, string group keys and set values become numbers or booleans by column type. */
  columns?: AllowList
  /** Match the AG Grid `inRangeInclusive` filter param. Default false: `inRange` excludes both ends. */
  inRangeInclusive?: boolean
  /**
   * The AG Grid `treeData` option (ADR 0022). `groupKeys` become `tree.keys`, typed by the key
   * column of `columns`. `rowGroupCols` must be empty.
   */
  treeData?: boolean
}

type Rec = Record<string, unknown>
const fail = (message: string): never => {
  throw new AgGridTranslationError(message)
}
const get = (o: Rec, k: string): unknown => (Object.hasOwn(o, k) ? o[k] : undefined)
const rec = (v: unknown, what: string): Rec =>
  isPlainObject(v) ? v : fail(`${what} must be an object`)
const arr = (v: unknown, what: string): unknown[] =>
  isArray(v)
    ? v.length <= LIMITS.maxList
      ? v
      : fail(`${what} is too long`)
    : fail(`${what} must be an array`)
const str = (v: unknown, what: string): string =>
  isString(v) ? v : fail(`${what} must be a string`)

/**
 * A filter that no row passes, for an empty set selection: Lattice `in` lists are never empty.
 * shortcut: the column must allow `blank` and `notBlank`; add a protocol `false` node if that is a problem.
 */
const nothing = (column: string): FilterNode => ({
  op: 'and',
  nodes: [
    { column, op: 'blank' },
    { column, op: 'notBlank' },
  ],
})

/**
 * Translate an AG Grid server-side row model request (`IServerSideGetRowsRequest`) into a Lattice
 * `RowsRequest`. Both filter grammars map into the one Lattice filter tree. The result is not yet
 * trusted: the server must still call `parseRowsRequest` with its allow-list.
 */
export function fromAgGrid(
  request: IServerSideGetRowsRequest,
  options: FromAgGridOptions = {},
): RowsRequest {
  const r = rec(request, 'request')
  const types = new Map<string, ColumnType>((options.columns ?? []).map(c => [c.name, c.type]))
  const t = new Translator(types, options.inRangeInclusive === true)

  const startRow = get(r, 'startRow') ?? 0
  if (!isSafeInteger(startRow)) fail('startRow must be an integer')
  const endRow = get(r, 'endRow') ?? (startRow as number) + LIMITS.maxPage
  if (!isSafeInteger(endRow)) fail('endRow must be an integer')

  const ids = (k: string) =>
    arr(get(r, k) ?? [], k).map((c, i) => str(rec(c, `${k}[${i}]`)['id'], `${k}[${i}].id`))
  const by = ids('rowGroupCols')
  const tree = options.treeData === true
  if (tree && by.length > 0) fail('tree data has no row group columns')
  const keyColumn = (options.columns ?? []).find(c => c.key === true)?.name ?? ''
  const keys = arr(get(r, 'groupKeys') ?? [], 'groupKeys').map((k, i) =>
    t.coerce(tree ? keyColumn : (by[i] ?? ''), str(k, `groupKeys[${i}]`)),
  )
  const values: Aggregate[] = arr(get(r, 'valueCols') ?? [], 'valueCols').map((c, i) => {
    const o = rec(c, `valueCols[${i}]`)
    const id = str(get(o, 'id'), `valueCols[${i}].id`)
    const fn = str(
      get(o, 'aggFunc') ?? fail(`valueCols[${i}] has no aggFunc`),
      `valueCols[${i}].aggFunc`,
    )
    return { column: id, fn: fn as AggregateFn, as: id }
  })
  const sort = arr(get(r, 'sortModel') ?? [], 'sortModel').map((s, i) => {
    const o = rec(s, `sortModel[${i}]`)
    if (get(o, 'type') === 'absolute') fail('sort type "absolute" has no Lattice mapping')
    const dir = get(o, 'sort')
    if (dir !== 'asc' && dir !== 'desc') return fail(`sortModel[${i}].sort must be "asc" or "desc"`)
    return { column: str(get(o, 'colId'), `sortModel[${i}].colId`), dir: dir as 'asc' | 'desc' }
  })
  const pivotBy = ids('pivotCols')
  const pivot = get(r, 'pivotMode') === true && pivotBy.length > 0

  const out: RowsRequest = {
    v: 1,
    range: { start: startRow as number, end: endRow as number },
    sort,
    filter: t.filterModel(get(r, 'filterModel')),
    group: { by, keys: tree ? [] : keys },
    aggregate: pivot ? [] : values,
  }
  if (pivot) out.pivot = { by: pivotBy, values }
  if (tree) out.tree = { keys }
  return out
}

class Translator {
  constructor(
    private readonly types: Map<string, ColumnType>,
    private readonly inclusive: boolean,
  ) {}

  /** AG Grid sends group keys and set values as strings. */
  coerce(column: string, v: string): Scalar {
    const type = this.types.get(column)
    if (type === 'number') {
      const n = Number(v)
      return v.trim() !== '' && Number.isFinite(n)
        ? n
        : fail(`"${v}" is not a number for "${column}"`)
    }
    if (type === 'boolean')
      return v === 'true' ? true : v === 'false' ? false : fail(`"${v}" is not a boolean`)
    return v
  }

  filterModel(model: unknown): FilterNode | null {
    if (isNull(model) || isUndefined(model)) return null
    const m = rec(model, 'filterModel')
    const ft = get(m, 'filterType')
    // The advanced model is one node: a join, or a leaf with a colId. The column model is keyed by colId.
    if (ft === 'join' || (isString(ft) && isString(get(m, 'colId')))) return this.advanced(m, 1)
    const keys = Object.keys(m)
    if (keys.length > LIMITS.maxList) fail('filterModel has too many columns')
    return all(
      'and',
      keys.map(colId => this.column(colId, m[colId], 1)),
    )
  }

  private column(colId: string, model: unknown, depth: number): FilterNode | null {
    if (depth > 3) fail('filter model is nested too deep')
    if (isNull(model) || isUndefined(model)) return null
    const m = rec(model, `filterModel.${colId}`)
    const ft = get(m, 'filterType')
    if (ft === 'multi') {
      const children = get(m, 'filterModels')
      if (isNull(children) || isUndefined(children)) return null
      return all(
        'and',
        arr(children, 'filterModels').map(c => this.column(colId, c, depth + 1)),
      )
    }
    if (Object.hasOwn(m, 'operator')) {
      const op = get(m, 'operator')
      if (op !== 'AND' && op !== 'OR') fail('operator must be "AND" or "OR"')
      const conditions = arr(get(m, 'conditions'), 'conditions').map(c =>
        this.column(colId, c, depth + 1),
      )
      return all(op === 'AND' ? 'and' : 'or', conditions)
    }
    if (ft === 'set') return this.set(colId, arr(get(m, 'values'), 'values'), 'isAnyOf')
    if (ft === 'date')
      return this.simple(colId, get(m, 'type'), get(m, 'dateFrom'), get(m, 'dateTo'), 'date')
    if (ft === 'bigint') fail('bigint filters have no Lattice mapping')
    if (!isUndefined(ft) && ft !== 'text' && ft !== 'number')
      fail(`unknown filterType "${String(ft)}"`)
    return this.simple(colId, get(m, 'type'), get(m, 'filter'), get(m, 'filterTo'), 'scalar')
  }

  private advanced(m: Rec, depth: number): FilterNode | null {
    if (depth > LIMITS.maxFilterDepth)
      fail(`advanced filter depth is at most ${LIMITS.maxFilterDepth}`)
    const ft = get(m, 'filterType')
    if (ft === 'join') {
      const type = get(m, 'type')
      if (type !== 'AND' && type !== 'OR') fail('join type must be "AND" or "OR"')
      const conditions = arr(get(m, 'conditions'), 'conditions').map(c =>
        this.advanced(rec(c, 'condition'), depth + 1),
      )
      return all(type === 'AND' ? 'and' : 'or', conditions)
    }
    const colId = str(get(m, 'colId'), 'colId')
    const type = get(m, 'type')
    switch (ft) {
      case 'set':
        if (type !== 'isAnyOf' && type !== 'isNoneOf')
          return fail('set type must be "isAnyOf" or "isNoneOf"')
        return this.set(colId, arr(get(m, 'values'), 'values'), type)
      case 'boolean':
        if (type === 'true' || type === 'false')
          return { column: colId, op: 'eq', value: type === 'true' }
        return this.simple(colId, type, undefined, undefined, 'scalar')
      case 'text':
      case 'object':
      case 'number':
        return this.simple(colId, type, get(m, 'filter'), get(m, 'filterTo'), 'scalar')
      case 'date':
      case 'dateString':
      case 'dateTime':
      case 'dateTimeString':
        return this.simple(colId, type, get(m, 'filter'), get(m, 'filterTo'), 'date')
      case 'bigint':
        return fail('bigint filters have no Lattice mapping')
      default:
        return fail(`unknown filterType "${String(ft)}"`)
    }
  }

  private set(colId: string, values: unknown[], type: 'isAnyOf' | 'isNoneOf'): FilterNode | null {
    const hasNull = values.some(isNull)
    const keys = values.filter(v => !isNull(v)).map(v => this.coerce(colId, str(v, 'set value')))
    if (type === 'isAnyOf') {
      const nodes: FilterNode[] = []
      if (keys.length) nodes.push({ column: colId, op: 'in', value: keys })
      if (hasNull) nodes.push({ column: colId, op: 'blank' })
      return all('or', nodes) ?? nothing(colId)
    }
    const nodes: FilterNode[] = []
    if (keys.length) nodes.push({ column: colId, op: 'notIn', value: keys })
    if (hasNull) nodes.push({ column: colId, op: 'notBlank' })
    return all('and', nodes)
  }

  private simple(
    colId: string,
    type: unknown,
    from: unknown,
    to: unknown,
    kind: 'scalar' | 'date',
  ): FilterNode | null {
    const value = (v: unknown): Scalar => {
      if (kind === 'date') return str(v, `${colId} date`).replace(' ', 'T')
      if (isString(v) || isNumber(v) || isBoolean(v)) return v
      return fail(`${colId}: the filter value is missing`)
    }
    const leaf = (
      op: 'eq' | 'ne' | 'lt' | 'lte' | 'gt' | 'gte' | 'contains' | 'startsWith' | 'endsWith',
    ): FilterNode => ({
      column: colId,
      op,
      value: value(from),
    })
    switch (type) {
      case undefined:
      case null:
      case 'empty':
        return null
      case 'equals':
        return leaf('eq')
      case 'notEqual':
        return leaf('ne')
      case 'lessThan':
        return leaf('lt')
      case 'lessThanOrEqual':
        return leaf('lte')
      case 'greaterThan':
        return leaf('gt')
      case 'greaterThanOrEqual':
        return leaf('gte')
      case 'contains':
        return leaf('contains')
      case 'notContains':
        return { op: 'not', node: leaf('contains') }
      case 'startsWith':
        return leaf('startsWith')
      case 'endsWith':
        return leaf('endsWith')
      case 'blank':
        return { column: colId, op: 'blank' }
      case 'notBlank':
        return { column: colId, op: 'notBlank' }
      case 'inRange': {
        const lo = value(from)
        const hi = value(to)
        if (this.inclusive) return { column: colId, op: 'between', value: [lo, hi] }
        return {
          op: 'and',
          nodes: [
            { column: colId, op: 'gt', value: lo },
            { column: colId, op: 'lt', value: hi },
          ],
        }
      }
      default:
        // Date presets (today, last7Days, ...) depend on the clock and time zone; custom options run client code.
        return fail(`${colId}: filter option "${String(type)}" has no Lattice mapping`)
    }
  }
}

/** Join the non-null nodes. One node stays as it is; no nodes is no filter. */
function all(op: 'and' | 'or', nodes: (FilterNode | null)[]): FilterNode | null {
  const list = nodes.filter((n): n is FilterNode => n !== null)
  if (list.length === 0) return null
  return list.length === 1 ? list[0]! : { op, nodes: list }
}

/**
 * The AG Grid grid options for server-side tree data over a Lattice server (ADR 0022). A row
 * with `$count > 0` has children. Its group key is the row key, as a string.
 */
export function agGridTree(key: string) {
  const count = (row: Record<string, unknown>) => {
    const n = row[GROUP_COUNT_KEY]
    return isNumber(n) ? n : 0
  }
  return {
    treeData: true as const,
    isServerSideGroup: (row: Record<string, unknown>) => count(row) > 0,
    getServerSideGroupKey: (row: Record<string, unknown>) => String(row[key]),
    getChildCount: count,
  }
}

/**
 * Translate a Lattice `RowsResponse` into AG Grid `LoadSuccessParams`. Pivot fields become AG Grid
 * pivot result fields: the pivot keys and the value key, joined with `_` (the default
 * `serverSidePivotResultFieldSeparator`).
 *
 * Pass the AG Grid request to get `grandTotalData`. AG Grid replaces its grand total row with any
 * `grandTotalData`, so it is sent only for a root request (no group keys).
 */
export function toAgGrid(
  response: RowsResponse,
  request?: IServerSideGetRowsRequest,
): LoadSuccessParams<Record<string, unknown>> {
  const out: LoadSuccessParams<Record<string, unknown>> = { rowData: response.rows }
  if (response.pivotColumns) {
    const rename = new Map(
      response.pivotColumns.map(p => [p.field, [...p.keys.map(k => String(k)), p.value].join('_')]),
    )
    out.rowData = response.rows.map(row =>
      Object.fromEntries(Object.entries(row).map(([k, v]) => [rename.get(k) ?? k, v])),
    )
    out.pivotResultFields = [...rename.values()]
  }
  if (response.count !== undefined) out.rowCount = response.count
  if (response.total !== undefined && request && (request.groupKeys ?? []).length === 0) {
    out.grandTotalData = response.total
  }
  return out
}
