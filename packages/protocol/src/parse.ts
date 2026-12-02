import {
  isArray,
  isBoolean,
  isNull,
  isNumber,
  isPlainObject,
  isSafeInteger,
  isString,
} from '@sindresorhus/is'
import { LIMITS } from './limits'
import {
  AGGREGATE_FNS,
  FILTER_OPS,
  GROUP_COUNT_KEY,
  TREE_PATH_SEPARATOR,
  type Aggregate,
  type AggregateFn,
  type AllowList,
  type ColumnSchema,
  type ColumnType,
  type FilterNode,
  type FilterOp,
  type GroupKey,
  type IssueCode,
  type ParseResult,
  type RowsRequest,
  type Scalar,
  type SortItem,
} from './types'

/** Names that must never become an object key that the client controls. */
export const RESERVED_NAMES: ReadonlySet<string> = new Set([
  '__proto__',
  'constructor',
  'prototype',
])
const IDENTIFIER = /^[A-Za-z_][A-Za-z0-9_]*$/
/**
 * No string in a request can hold U+0000 (Postgres cannot store it in text) or a lone UTF-16
 * surrogate (Ruby and Python reject invalid UTF-8). With the `u` flag, `\p{Cs}` matches only a
 * lone surrogate.
 */
const badString = (s: string) => s.includes('\u0000') || /\p{Cs}/u.test(s)
const BAD_STRING = 'must not contain U+0000 or a lone surrogate'

/**
 * Date-only or date-time, ISO 8601. A date-time without a zone is UTC. The written year is 0001
 * to 9999. The groups are year, month, day, hour, minute, second, fraction, offset hour and
 * offset minute.
 */
export const ISO_DATE =
  /^(?!0000)(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2})(?::(\d{2})(\.\d{1,9})?)?(?:Z|[+-](\d{2}):(\d{2}))?)?$/

const SCALAR_OPS = new Set<FilterOp>([
  'eq',
  'ne',
  'lt',
  'lte',
  'gt',
  'gte',
  'contains',
  'startsWith',
  'endsWith',
])
const TEXT_OPS = new Set<FilterOp>(['contains', 'startsWith', 'endsWith'])
const ORDER_OPS = new Set<FilterOp>(['lt', 'lte', 'gt', 'gte', 'between'])

/** The default output key of an aggregate: `as`, else `fn(column)`. */
export function aggregateKey(a: Aggregate): string {
  return a.as ?? `${a.fn}(${a.column})`
}

/** True when the op makes sense for the column type. */
export function opFitsType(op: FilterOp, type: ColumnType): boolean {
  if (TEXT_OPS.has(op)) return type === 'string'
  if (op === 'inRange') return type === 'date'
  if (ORDER_OPS.has(op)) return type !== 'boolean'
  return true
}

export function aggregateFitsType(fn: AggregateFn, type: ColumnType): boolean {
  return fn === 'sum' || fn === 'avg' ? type === 'number' : true
}

/**
 * True when the string has the `ISO_DATE` form and each field exists on the calendar. Hour 24 is
 * permitted only as `24:00`, `24:00:00` or with a zero fraction (the ISO 8601 end of the day).
 */
export function isDateString(value: unknown): value is string {
  const m = isString(value) ? ISO_DATE.exec(value) : null
  if (!m) return false
  const [y, mo, d, h, mi, s, frac, oh, om] = m.slice(1).map(x => Number(x ?? 0))
  const leap = y % 4 === 0 && (y % 100 !== 0 || y % 400 === 0)
  const days = mo === 2 ? (leap ? 29 : 28) : [4, 6, 9, 11].includes(mo) ? 30 : 31
  const endOfDay = h === 24 && mi === 0 && s === 0 && frac === 0
  return (
    mo >= 1 &&
    mo <= 12 &&
    d >= 1 &&
    d <= days &&
    (h < 24 || endOfDay) &&
    mi < 60 &&
    s < 60 &&
    oh < 24 &&
    om < 60
  )
}

class Issues {
  readonly list: { path: string; code: IssueCode; message: string }[] = []
  add(path: string, code: IssueCode, message: string) {
    if (this.list.length < LIMITS.maxErrors) this.list.push({ path, code, message })
  }
}

type Rec = Record<string, unknown>

/**
 * Validate a request against the server allow-list. This is the trust boundary of every server.
 * It never throws. On success it returns a fresh copy that holds only known keys.
 */
export function parseRowsRequest(input: unknown, allowList: AllowList): ParseResult<RowsRequest> {
  const columns = new Map<string, ColumnSchema>(allowList.map(c => [c.name, c]))
  const issues = new Issues()
  const p = new Parser(
    columns,
    allowList.some(c => c.key === true),
    issues,
  )
  const value = p.request(input)
  return issues.list.length === 0 && value
    ? { ok: true, value }
    : { ok: false, errors: issues.list }
}

class Parser {
  private nodes = 0
  private values = 0
  private stopped = false

  constructor(
    private readonly columns: Map<string, ColumnSchema>,
    private readonly hasKey: boolean,
    private readonly issues: Issues,
  ) {}

  private err(path: string, code: IssueCode, message: string) {
    this.issues.add(path, code, message)
  }

  /** A plain object with only the given keys, or undefined. */
  private obj(input: unknown, path: string, keys: readonly string[]): Rec | undefined {
    if (!isPlainObject(input)) {
      this.err(path, 'invalid', 'must be an object')
      return undefined
    }
    for (const k of Object.keys(input)) {
      if (!keys.includes(k))
        this.err(path ? `${path}.${k}` : k, 'unknown_key', `unknown key "${k}"`)
    }
    return input
  }

  private get(o: Rec, k: string): unknown {
    return Object.hasOwn(o, k) ? o[k] : undefined
  }

  private list(input: unknown, path: string, max: number, min = 0): unknown[] | undefined {
    if (!isArray(input)) {
      this.err(path, 'invalid', 'must be an array')
      return undefined
    }
    if (input.length > max) {
      this.err(path, 'too_long', `at most ${max} items`)
      return undefined
    }
    if (input.length < min) {
      this.err(path, 'invalid', `at least ${min} items`)
      return undefined
    }
    return input
  }

  private str(input: unknown, path: string, max: number): string | undefined {
    if (!isString(input)) {
      this.err(path, 'invalid', 'must be a string')
      return undefined
    }
    if (input.length > max) {
      this.err(path, 'too_long', `at most ${max} characters`)
      return undefined
    }
    if (badString(input)) {
      this.err(path, 'bad_string', BAD_STRING)
      return undefined
    }
    return input
  }

  private column(input: unknown, path: string): ColumnSchema | undefined {
    const name = this.str(input, path, LIMITS.maxString)
    if (name === undefined) return undefined
    const col = this.columns.get(name)
    if (!col) this.err(path, 'unknown_column', `unknown column "${name}"`)
    return col
  }

  /** A value of the column type. `null` only when `nullable`. */
  private scalar(
    input: unknown,
    type: ColumnType,
    path: string,
    nullable = false,
  ): Scalar | null | undefined {
    if (nullable && isNull(input)) return null
    const ok =
      type === 'string'
        ? isString(input)
        : type === 'number'
          ? isNumber(input) && Number.isFinite(input)
          : type === 'boolean'
            ? isBoolean(input)
            : isDateString(input)
    if (!ok) {
      this.err(path, 'invalid', `must be a ${type}`)
      return undefined
    }
    if (isString(input) && input.length > LIMITS.maxString) {
      this.err(path, 'too_long', `at most ${LIMITS.maxString} characters`)
      return undefined
    }
    if (isString(input) && badString(input)) {
      this.err(path, 'bad_string', BAD_STRING)
      return undefined
    }
    return input as Scalar
  }

  request(input: unknown): RowsRequest | undefined {
    const keys = [
      'v',
      'range',
      'sort',
      'filter',
      'search',
      'group',
      'aggregate',
      'pivot',
      'columns',
      'count',
      'tree',
    ]
    const o = this.obj(input, '', keys)
    if (!o) return undefined
    if (this.get(o, 'v') !== 1) this.err('v', 'invalid', 'must be 1')

    const range = this.range(this.get(o, 'range'))
    const sort = this.sort(this.get(o, 'sort'))
    const rawFilter = this.get(o, 'filter')
    const filter = isNull(rawFilter) ? null : this.filter(rawFilter, 'filter', 1)
    const group = this.group(this.get(o, 'group'))
    const aggregate = this.aggregates(this.get(o, 'aggregate'), 'aggregate', group?.by ?? [])

    const out: RowsRequest = {
      v: 1,
      range: range!,
      sort: sort!,
      filter: filter ?? null,
      group: group!,
      aggregate: aggregate!,
    }
    if (Object.hasOwn(o, 'search')) {
      const s = this.str(o['search'], 'search', LIMITS.maxSearch)
      if (s !== undefined) out.search = s
    }
    if (Object.hasOwn(o, 'pivot')) {
      const pivot = this.pivot(o['pivot'])
      if (pivot) out.pivot = pivot
    }
    if (Object.hasOwn(o, 'columns')) {
      const cols = this.list(o['columns'], 'columns', LIMITS.maxList)
      if (cols) {
        const names = cols.map((c, i) => this.column(c, `columns[${i}]`)?.name)
        out.columns = names.filter(isString)
      }
    }
    if (Object.hasOwn(o, 'count')) {
      if (isBoolean(o['count'])) out.count = o['count']
      else this.err('count', 'invalid', 'must be a boolean')
    }
    if (Object.hasOwn(o, 'tree')) {
      const tree = this.tree(o['tree'], out)
      if (tree) out.tree = tree
    }
    return range && sort && group && aggregate && filter !== undefined ? out : undefined
  }

  private range(input: unknown): RowsRequest['range'] | undefined {
    const isOffset =
      isPlainObject(input) && (Object.hasOwn(input, 'start') || Object.hasOwn(input, 'end'))
    if (isOffset) {
      const o = this.obj(input, 'range', ['start', 'end'])!
      const { start, end } = o
      if (!isSafeInteger(start) || start < 0 || !isSafeInteger(end) || end < start) {
        this.err('range', 'bad_range', 'needs integers with 0 <= start <= end')
        return undefined
      }
      if (end - start > LIMITS.maxPage) {
        this.err('range', 'bad_range', `at most ${LIMITS.maxPage} rows`)
        return undefined
      }
      return { start, end }
    }
    const o = this.obj(input, 'range', ['after', 'before', 'limit'])
    if (!o) return undefined
    const limit = this.get(o, 'limit')
    if (!isSafeInteger(limit) || limit < 1 || limit > LIMITS.maxPage) {
      this.err('range.limit', 'bad_range', `needs an integer from 1 to ${LIMITS.maxPage}`)
      return undefined
    }
    if (Object.hasOwn(o, 'after') && Object.hasOwn(o, 'before')) {
      this.err('range', 'bad_range', 'use after or before, not both')
      return undefined
    }
    if (!this.hasKey) {
      this.err('range', 'bad_range', 'cursor paging needs a key column')
      return undefined
    }
    const out: { after?: string; before?: string; limit: number } = { limit }
    for (const k of ['after', 'before'] as const) {
      if (!Object.hasOwn(o, k)) continue
      const s = this.str(o[k], `range.${k}`, LIMITS.maxCursor)
      if (s === undefined) return undefined
      out[k] = s
    }
    return out
  }

  private sort(input: unknown): SortItem[] | undefined {
    const items = this.list(input, 'sort', LIMITS.maxSort)
    if (!items) return undefined
    const out: SortItem[] = []
    items.forEach((item, i) => {
      const path = `sort[${i}]`
      const o = this.obj(item, path, ['column', 'dir', 'nulls'])
      if (!o) return
      const col = this.column(this.get(o, 'column'), `${path}.column`)
      if (col && col.sort !== true)
        this.err(`${path}.column`, 'not_sortable', `cannot sort by "${col.name}"`)
      const dir = this.get(o, 'dir')
      if (dir !== 'asc' && dir !== 'desc')
        this.err(`${path}.dir`, 'invalid', 'must be "asc" or "desc"')
      const nulls = this.get(o, 'nulls')
      if (Object.hasOwn(o, 'nulls') && nulls !== 'first' && nulls !== 'last') {
        this.err(`${path}.nulls`, 'invalid', 'must be "first" or "last"')
      }
      if (!col || (dir !== 'asc' && dir !== 'desc')) return
      const s: SortItem = { column: col.name, dir }
      if (nulls === 'first' || nulls === 'last') s.nulls = nulls
      out.push(s)
    })
    return out
  }

  private filter(input: unknown, path: string, depth: number): FilterNode | undefined {
    if (this.stopped) return undefined
    if (depth > LIMITS.maxFilterDepth) {
      this.err(path, 'too_deep', `filter depth is at most ${LIMITS.maxFilterDepth}`)
      this.stopped = true
      return undefined
    }
    if (++this.nodes > LIMITS.maxFilterNodes) {
      this.err('filter', 'too_long', `at most ${LIMITS.maxFilterNodes} filter nodes`)
      this.stopped = true
      return undefined
    }
    if (!isPlainObject(input)) {
      this.err(path, 'invalid', 'must be an object')
      return undefined
    }
    const op = Object.hasOwn(input, 'op') ? input['op'] : undefined
    if (op === 'and' || op === 'or') {
      const o = this.obj(input, path, ['op', 'nodes'])!
      const nodes = this.list(this.get(o, 'nodes'), `${path}.nodes`, LIMITS.maxList, 1)
      if (!nodes) return undefined
      const out: FilterNode[] = []
      for (let i = 0; i < nodes.length && !this.stopped; i++) {
        const n = this.filter(nodes[i], `${path}.nodes[${i}]`, depth + 1)
        if (n) out.push(n)
      }
      return out.length === nodes.length ? { op, nodes: out } : undefined
    }
    if (op === 'not') {
      const o = this.obj(input, path, ['op', 'node'])!
      const node = this.filter(this.get(o, 'node'), `${path}.node`, depth + 1)
      return node ? { op, node } : undefined
    }
    return this.leaf(input, path)
  }

  private leaf(input: Rec, path: string): FilterNode | undefined {
    const op = this.get(input, 'op')
    if (!isString(op) || !(FILTER_OPS as readonly string[]).includes(op)) {
      this.obj(input, path, ['column', 'op', 'value'])
      this.err(`${path}.op`, 'invalid', 'unknown op')
      return undefined
    }
    const fop = op as FilterOp
    const noValue = fop === 'blank' || fop === 'notBlank'
    this.obj(input, path, noValue ? ['column', 'op'] : ['column', 'op', 'value'])
    const col = this.column(this.get(input, 'column'), `${path}.column`)
    if (!col) return undefined
    if (!col.filter?.includes(fop) || !opFitsType(fop, col.type)) {
      this.err(`${path}.op`, 'op_not_allowed', `op "${fop}" is not allowed on "${col.name}"`)
      return undefined
    }
    if (noValue) return { column: col.name, op: fop as 'blank' | 'notBlank' }
    const raw = this.get(input, 'value')
    const vpath = `${path}.value`
    if (SCALAR_OPS.has(fop)) {
      const v = this.scalar(raw, col.type, vpath)
      return v === undefined || v === null
        ? undefined
        : ({ column: col.name, op: fop, value: v } as FilterNode)
    }
    const min = fop === 'in' || fop === 'notIn' ? 1 : 2
    const max = min === 1 ? LIMITS.maxList : 2
    const items = this.list(raw, vpath, max, min)
    if (!items) return undefined
    this.values += items.length
    if (this.values > LIMITS.maxFilterValues) {
      this.err(vpath, 'too_long', `at most ${LIMITS.maxFilterValues} values in one filter`)
      this.stopped = true
      return undefined
    }
    const values = items.map((v, i) => this.scalar(v, col.type, `${vpath}[${i}]`))
    if (!values.every(v => v !== undefined && v !== null)) return undefined
    return { column: col.name, op: fop, value: values } as FilterNode
  }

  private group(input: unknown): RowsRequest['group'] | undefined {
    const o = this.obj(input, 'group', ['by', 'keys'])
    if (!o) return undefined
    const by = this.groupColumns(this.get(o, 'by'), 'group.by')
    const keys = this.list(this.get(o, 'keys'), 'group.keys', LIMITS.maxGroupBy)
    if (!by || !keys) return undefined
    if (keys.length > by.length) {
      this.err('group.keys', 'too_many_keys', 'keys.length must be at most by.length')
      return undefined
    }
    const out: GroupKey[] = []
    keys.forEach((k, i) => {
      const v = this.scalar(k, this.columns.get(by[i]!)!.type, `group.keys[${i}]`, true)
      if (v !== undefined) out.push(v)
    })
    return out.length === keys.length ? { by, keys: out } : undefined
  }

  private groupColumns(input: unknown, path: string): string[] | undefined {
    const items = this.list(input, path, LIMITS.maxGroupBy)
    if (!items) return undefined
    const out: string[] = []
    items.forEach((item, i) => {
      const col = this.column(item, `${path}[${i}]`)
      if (col && col.group !== true)
        this.err(`${path}[${i}]`, 'not_groupable', `cannot group by "${col.name}"`)
      else if (col) out.push(col.name)
    })
    return out.length === items.length ? out : undefined
  }

  private aggregates(
    input: unknown,
    path: string,
    taken: readonly string[],
  ): Aggregate[] | undefined {
    const items = this.list(input, path, LIMITS.maxList)
    if (!items) return undefined
    const out: Aggregate[] = []
    const used = new Set<string>([...taken, GROUP_COUNT_KEY])
    items.forEach((item, i) => {
      const p = `${path}[${i}]`
      const o = this.obj(item, p, ['column', 'fn', 'as'])
      if (!o) return
      const col = this.column(this.get(o, 'column'), `${p}.column`)
      const fn = this.get(o, 'fn')
      if (!isString(fn) || !(AGGREGATE_FNS as readonly string[]).includes(fn)) {
        this.err(`${p}.fn`, 'invalid', 'unknown aggregate fn')
        return
      }
      const afn = fn as AggregateFn
      if (!col) return
      if (!col.aggregate?.includes(afn) || !aggregateFitsType(afn, col.type)) {
        this.err(`${p}.fn`, 'aggregate_not_allowed', `"${afn}" is not allowed on "${col.name}"`)
        return
      }
      const a: Aggregate = { column: col.name, fn: afn }
      if (Object.hasOwn(o, 'as')) {
        const as = o['as']
        if (isString(as) && badString(as)) {
          this.err(`${p}.as`, 'bad_string', BAD_STRING)
          return
        }
        if (!isString(as) || as.length > 64 || !IDENTIFIER.test(as) || RESERVED_NAMES.has(as)) {
          this.err(`${p}.as`, 'invalid', 'must be an identifier of at most 64 characters')
          return
        }
        a.as = as
      }
      const key = aggregateKey(a)
      if (used.has(key)) {
        this.err(`${p}.as`, 'invalid', `duplicate output key "${key}"`)
        return
      }
      used.add(key)
      out.push(a)
    })
    return out.length === items.length ? out : undefined
  }

  /** Tree data: the path of row keys to the parent row. Not with group, pivot or aggregate. */
  private tree(input: unknown, req: RowsRequest): RowsRequest['tree'] | undefined {
    const o = this.obj(input, 'tree', ['keys'])
    if (!o) return undefined
    const all = [...this.columns.values()]
    const key = all.find(c => c.key === true)
    const treeColumn = all.find(c => c.parent === true || c.path === true)
    if (!key || !treeColumn) {
      this.err('tree', 'invalid', 'tree data needs a key column and a parent or path column')
      return undefined
    }
    if (req.group?.by.length || req.pivot || req.aggregate?.length) {
      this.err('tree', 'invalid', 'tree data cannot have group, pivot or aggregate')
      return undefined
    }
    const keys = this.get(o, 'keys')
    if (isArray(keys) && keys.length > LIMITS.maxTreeDepth) {
      this.err('tree.keys', 'too_deep', `tree depth is at most ${LIMITS.maxTreeDepth}`)
      return undefined
    }
    const items = this.list(keys, 'tree.keys', LIMITS.maxTreeDepth)
    if (!items) return undefined
    const out: Scalar[] = []
    items.forEach((k, i) => {
      const path = `tree.keys[${i}]`
      const v = this.scalar(k, key.type, path)
      if (v === undefined || v === null) return
      // A number key is an integer, so each port writes it in a path the same way.
      if (isNumber(v) && !isSafeInteger(v)) this.err(path, 'invalid', 'must be an integer')
      else if (treeColumn.path === true && isString(v) && v.includes(TREE_PATH_SEPARATOR))
        this.err(path, 'invalid', `must not contain "${TREE_PATH_SEPARATOR}"`)
      else out.push(v)
    })
    return out.length === items.length ? { keys: out } : undefined
  }

  private pivot(input: unknown): RowsRequest['pivot'] | undefined {
    const o = this.obj(input, 'pivot', ['by', 'values'])
    if (!o) return undefined
    const by = this.groupColumns(this.get(o, 'by'), 'pivot.by')
    const values = this.aggregates(this.get(o, 'values'), 'pivot.values', [])
    return by && values ? { by, values } : undefined
  }
}
