/** The Lattice protocol, version 1 (plan 5.3, ADR 0005). Plain data: every message is JSON. */

export const PROTOCOL_VERSION = 1

/** A cell value that a filter, a group key or a pivot key can hold. */
export type Scalar = string | number | boolean

/** A group key or a pivot key. `null` is the group of empty values. */
export type GroupKey = Scalar | null

export type ColumnType = 'string' | 'number' | 'boolean' | 'date'

/** The closed list of leaf ops. */
export const FILTER_OPS = [
  'eq',
  'ne',
  'lt',
  'lte',
  'gt',
  'gte',
  'in',
  'notIn',
  'contains',
  'startsWith',
  'endsWith',
  'blank',
  'notBlank',
  'between',
  'inRange',
] as const
export type FilterOp = (typeof FILTER_OPS)[number]

export const AGGREGATE_FNS = ['sum', 'avg', 'min', 'max', 'count', 'first', 'last'] as const
export type AggregateFn = (typeof AGGREGATE_FNS)[number]

/** Ops with one scalar value. */
export type ScalarOp =
  'eq' | 'ne' | 'lt' | 'lte' | 'gt' | 'gte' | 'contains' | 'startsWith' | 'endsWith'
export type ListOp = 'in' | 'notIn'
export type RangeOp = 'between' | 'inRange'
export type BlankOp = 'blank' | 'notBlank'

export type FilterLeaf =
  | { column: string; op: ScalarOp; value: Scalar }
  | { column: string; op: ListOp; value: Scalar[] }
  | { column: string; op: RangeOp; value: [Scalar, Scalar] }
  | { column: string; op: BlankOp }

/** One typed tree: `and`, `or`, `not` and leaf nodes. */
export type FilterNode =
  | { op: 'and'; nodes: FilterNode[] }
  | { op: 'or'; nodes: FilterNode[] }
  | { op: 'not'; node: FilterNode }
  | FilterLeaf

export interface OffsetRange {
  /** First row, inclusive. */
  start: number
  /** Last row, exclusive. */
  end: number
}

/** Keyset paging. Cursors are opaque: only the server that made a cursor reads it. */
export interface CursorRange {
  after?: string
  before?: string
  limit: number
}

export interface SortItem {
  column: string
  dir: 'asc' | 'desc'
  /** Default `last`, for both directions. */
  nulls?: 'first' | 'last'
}

export interface Aggregate {
  column: string
  fn: AggregateFn
  /** The key of the value in the row. Default `fn(column)`, for example `sum(salary)`. */
  as?: string
}

export interface RowsRequest {
  v: 1
  range: OffsetRange | CursorRange
  sort: SortItem[]
  filter: FilterNode | null
  /** Quick search: a case-insensitive substring match on the columns with `search: true`. */
  search?: string
  /** `keys.length` is the level. Group rows when `keys.length < by.length`, else leaf rows. */
  group: { by: string[]; keys: GroupKey[] }
  aggregate: Aggregate[]
  pivot?: { by: string[]; values: Aggregate[] }
  /** Projection. The key column is always in the row. */
  columns?: string[]
  /** Ask for `count`. The server also sends `count` when the page is the last page. */
  count?: boolean
  /**
   * Tree data (ADR 0022): the rows of one tree level. `keys` is the path of row keys from a root
   * to the parent row. Empty `keys` gives the roots. Each row then has `$count`: the number of its
   * child rows that match the filter and the search.
   */
  tree?: { keys: Scalar[] }
}

/** One pivot result column. `field` is its key in each row. */
export interface PivotColumn {
  field: string
  /** The pivot key values, one for each `pivot.by` column. */
  keys: GroupKey[]
  /** The output key of the value aggregate (`Aggregate.as` or `fn(column)`). */
  value: string
}

export type Row = Record<string, unknown>

/** The key of the child row count in a group row. Column names cannot start with `$`. */
export const GROUP_COUNT_KEY = '$count'

export interface RowsResponse<R = Row> {
  rows: R[]
  /** The number of rows (or groups) in the scope of the request, before paging. */
  count?: number
  cursor?: { next?: string; prev?: string }
  pivotColumns?: PivotColumn[]
  /** The aggregates over all the rows in the scope of the request (the grand total at the root). */
  total?: Record<string, unknown>
}

/** One write from the client (`DataSource.mutate`). */
export type RowOp<R = Row> =
  | { type: 'add'; row: R; route?: GroupKey[]; index?: number }
  | { type: 'update'; id: string; changes: Partial<R> }
  | { type: 'remove'; id: string }

/** Live push from the server (`DataSource.subscribe`). The shape follows AG Grid's server-side transaction. */
export interface Transaction<R = Row> {
  v: 1
  /** The group path the change applies to. Empty or absent is the root. */
  route?: GroupKey[]
  add?: R[]
  addIndex?: number
  update?: R[]
  /** Row ids. */
  remove?: string[]
}

export type RowOpResult<R = Row> =
  { status: 'ok'; id: string; row?: R } | { status: 'error'; id?: string; message: string }

export interface MutateResult<R = Row> {
  /** One result for each op, in the same order. */
  results: RowOpResult<R>[]
  /** The change as the server applied it, so other clients see the same transaction. */
  transaction?: Transaction<R>
}

/**
 * One entry of the server allow-list. The allow-list is the trust boundary: a request can touch
 * only the columns, ops and aggregate functions that it names.
 */
export interface ColumnSchema {
  /** `[A-Za-z_][A-Za-z0-9_]*`. Never `__proto__`, `constructor` or `prototype`. */
  name: string
  type: ColumnType
  /** The unique row id. Exactly one column must have it for cursor paging. It is the last sort key. */
  key?: boolean
  filter?: readonly FilterOp[]
  sort?: boolean
  /** Group by this column, and pivot by it. */
  group?: boolean
  aggregate?: readonly AggregateFn[]
  /** Quick search looks in this column. String columns only. */
  search?: boolean
  /** Tree data: this column holds the key of the parent row, or null for a root. Same type as the key. */
  parent?: boolean
  /**
   * Tree data: this string column holds the keys of the ancestors from the root, joined with
   * `TREE_PATH_SEPARATOR`. A root has the empty string.
   */
  path?: boolean
}

/** The separator of the keys in a `path` column. A string key cannot contain it. */
export const TREE_PATH_SEPARATOR = '/'

export type AllowList = readonly ColumnSchema[]

export interface ProtocolIssue {
  /** A JSON path such as `filter.nodes[2].column`. */
  path: string
  code: IssueCode
  message: string
}

export type IssueCode =
  | 'invalid'
  | 'unknown_key'
  | 'unknown_column'
  | 'op_not_allowed'
  | 'aggregate_not_allowed'
  | 'not_sortable'
  | 'not_groupable'
  | 'bad_range'
  | 'bad_cursor'
  | 'too_many_keys'
  | 'too_deep'
  | 'too_long'
  /** A string holds U+0000. Postgres cannot store it. */
  | 'bad_string'
  /** The scope has more distinct pivot values than `LIMITS.maxPivotValues`. */
  | 'pivot_too_wide'

export type ParseResult<T> = { ok: true; value: T } | { ok: false; errors: ProtocolIssue[] }
