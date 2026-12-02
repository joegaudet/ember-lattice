import { isArray, isNumber, isPlainObject } from '@sindresorhus/is'
import { evaluate, ProtocolValidationError } from '../evaluate'
import { LIMITS } from '../limits'
import type {
  AllowList,
  FilterNode,
  IssueCode,
  ProtocolIssue,
  Row,
  RowsRequest,
  RowsResponse,
} from '../types'
import { peopleColumns, peopleRows, wideColumns, wideRows } from './dataset'

/** A request and the exact response every server must give. */
export interface ResponseCase {
  name: string
  dataset: string
  request: RowsRequest
  expected: RowsResponse
}
/** A cursor walk: send `request`, then follow `cursor.next` until it is absent. Cursors are opaque. */
export interface WalkCase {
  name: string
  dataset: string
  request: RowsRequest
  pages: Row[][]
  count: number
}
/** A request the server must reject with an error that has this code. */
export interface ErrorCase {
  name: string
  dataset: string
  request: unknown
  error: IssueCode
}
export type ConformanceCase = ResponseCase | WalkCase | ErrorCase

export interface ConformanceSuite {
  version: 1
  datasets: Record<string, { columns: AllowList; rows: Row[] }>
  cases: ConformanceCase[]
}

const base: RowsRequest = {
  v: 1,
  range: { start: 0, end: 100 },
  sort: [],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}
const req = (r: Partial<RowsRequest>): RowsRequest => ({ ...base, ...r })
const where = (filter: FilterNode): RowsRequest => req({ filter })

const responseCases: [string, RowsRequest][] = [
  ['all rows, key order', base],
  ['filter eq string is case-sensitive', where({ column: 'name', op: 'eq', value: 'ann' })],
  ['filter eq number', where({ column: 'salary', op: 'eq', value: 95 })],
  ['filter ne excludes null', where({ column: 'salary', op: 'ne', value: 95 })],
  ['filter lt', where({ column: 'salary', op: 'lt', value: 75 })],
  ['filter lte', where({ column: 'salary', op: 'lte', value: 75 })],
  ['filter gt', where({ column: 'salary', op: 'gt', value: 100 })],
  ['filter gte', where({ column: 'salary', op: 'gte', value: 110 })],
  ['filter in', where({ column: 'id', op: 'in', value: [2, 4, 99] })],
  ['filter notIn excludes null', where({ column: 'salary', op: 'notIn', value: [50, 60] })],
  ['filter contains ignores case', where({ column: 'name', op: 'contains', value: 'E' })],
  ['filter startsWith ignores case', where({ column: 'name', op: 'startsWith', value: 'f' })],
  ['filter endsWith ignores case', where({ column: 'name', op: 'endsWith', value: 'N' })],
  ['filter blank matches null and empty string', where({ column: 'name', op: 'blank' })],
  ['filter notBlank', where({ column: 'name', op: 'notBlank' })],
  ['filter blank on a number', where({ column: 'salary', op: 'blank' })],
  ['filter blank on a boolean is null only', where({ column: 'active', op: 'blank' })],
  ['filter contains a literal _', where({ column: 'name', op: 'contains', value: '_' })],
  ['filter startsWith a literal %', where({ column: 'name', op: 'startsWith', value: '%' })],
  ['quick search with a literal %', req({ search: '%' })],
  ['filter between is inclusive', where({ column: 'salary', op: 'between', value: [60, 85] })],
  [
    'filter inRange is half-open',
    where({ column: 'hired', op: 'inRange', value: ['2019-01-15', '2020-03-01'] }),
  ],
  [
    'filter between dates',
    where({ column: 'hired', op: 'between', value: ['2019-01-15', '2020-03-01'] }),
  ],
  ['filter date-time is UTC', where({ column: 'hired', op: 'gte', value: '2021-11-30T00:00:00Z' })],
  ['filter boolean eq', where({ column: 'active', op: 'eq', value: false })],
  ['filter boolean ne excludes null', where({ column: 'active', op: 'ne', value: true })],
  [
    'filter not over null is unknown',
    where({ op: 'not', node: { column: 'salary', op: 'gt', value: 90 } }),
  ],
  [
    'filter or over null is unknown',
    where({
      op: 'not',
      node: {
        op: 'or',
        nodes: [
          { column: 'salary', op: 'lt', value: 70 },
          { column: 'salary', op: 'gte', value: 70 },
        ],
      },
    }),
  ],
  [
    'filter and, or, not',
    where({
      op: 'and',
      nodes: [
        {
          op: 'or',
          nodes: [
            { column: 'dept', op: 'eq', value: 'eng' },
            { column: 'dept', op: 'blank' },
          ],
        },
        { op: 'not', node: { column: 'active', op: 'eq', value: false } },
      ],
    }),
  ],
  ['quick search ignores case, search columns only', req({ search: 'S' })],
  [
    'quick search with filter',
    req({ search: 'e', filter: { column: 'salary', op: 'gt', value: 80 } }),
  ],
  ['sort asc puts nulls last', req({ sort: [{ column: 'salary', dir: 'asc' }] })],
  ['sort desc puts nulls last', req({ sort: [{ column: 'salary', dir: 'desc' }] })],
  ['sort asc nulls first', req({ sort: [{ column: 'salary', dir: 'asc', nulls: 'first' }] })],
  ['sort desc nulls first', req({ sort: [{ column: 'hired', dir: 'desc', nulls: 'first' }] })],
  ['sort strings by code unit', req({ sort: [{ column: 'name', dir: 'asc' }] })],
  ['sort booleans', req({ sort: [{ column: 'active', dir: 'desc' }] })],
  [
    'sort two columns, then the key',
    req({
      sort: [
        { column: 'dept', dir: 'asc', nulls: 'first' },
        { column: 'region', dir: 'desc' },
      ],
    }),
  ],
  ['projection keeps the key', req({ columns: ['name', 'salary'] })],
  ['offset middle page has no count', req({ range: { start: 3, end: 6 } })],
  ['offset page with count', req({ range: { start: 3, end: 6 }, count: true })],
  ['offset last page has count', req({ range: { start: 10, end: 20 } })],
  ['offset past the end', req({ range: { start: 50, end: 60 } })],
  ['cursor first page', req({ range: { limit: 4 }, sort: [{ column: 'name', dir: 'desc' }] })],
  [
    'group level 0 with every aggregate',
    req({
      group: { by: ['dept'], keys: [] },
      aggregate: [
        { column: 'salary', fn: 'sum' },
        { column: 'salary', fn: 'avg' },
        { column: 'salary', fn: 'min' },
        { column: 'salary', fn: 'max' },
        { column: 'salary', fn: 'count' },
        { column: 'name', fn: 'first' },
        { column: 'name', fn: 'last', as: 'lastName' },
        { column: 'hired', fn: 'min' },
      ],
    }),
  ],
  [
    'group rows sorted desc nulls first',
    req({
      group: { by: ['dept'], keys: [] },
      sort: [{ column: 'dept', dir: 'desc', nulls: 'first' }],
    }),
  ],
  [
    'group level 1 under a key',
    req({
      group: { by: ['dept', 'region'], keys: ['eng'] },
      aggregate: [{ column: 'salary', fn: 'sum' }],
    }),
  ],
  ['leaf rows under two keys', req({ group: { by: ['dept', 'region'], keys: ['ops', 'west'] } })],
  ['leaf rows under a null key', req({ group: { by: ['dept'], keys: [null] } })],
  [
    'group by boolean',
    req({ group: { by: ['active'], keys: [] }, aggregate: [{ column: 'salary', fn: 'avg' }] }),
  ],
  [
    'group with filter and paging',
    req({
      group: { by: ['region'], keys: [] },
      filter: { column: 'salary', op: 'gt', value: 60 },
      range: { start: 0, end: 2 },
    }),
  ],
  [
    'first and last follow the sort',
    req({
      sort: [{ column: 'salary', dir: 'desc', nulls: 'first' }],
      aggregate: [
        { column: 'salary', fn: 'first' },
        { column: 'salary', fn: 'last' },
      ],
      range: { start: 0, end: 2 },
    }),
  ],
  [
    'aggregates over no values',
    req({
      filter: { column: 'id', op: 'eq', value: 3 },
      aggregate: [
        { column: 'salary', fn: 'sum' },
        { column: 'salary', fn: 'avg' },
        { column: 'salary', fn: 'min' },
        { column: 'salary', fn: 'count' },
      ],
    }),
  ],
  [
    'pivot by region under dept groups',
    req({
      group: { by: ['dept'], keys: [] },
      aggregate: [{ column: 'salary', fn: 'sum' }],
      pivot: {
        by: ['region'],
        values: [
          { column: 'salary', fn: 'sum' },
          { column: 'salary', fn: 'count' },
        ],
      },
    }),
  ],
  [
    'pivot at the leaf level gives one row',
    req({ pivot: { by: ['active'], values: [{ column: 'salary', fn: 'max' }] } }),
  ],
]

const walkCases: [string, RowsRequest][] = [
  ['cursor walk by key', req({ range: { limit: 5 } })],
  [
    'cursor walk with nulls and ties',
    req({
      range: { limit: 3 },
      sort: [
        { column: 'salary', dir: 'desc', nulls: 'first' },
        { column: 'dept', dir: 'asc' },
      ],
    }),
  ],
  ['cursor walk over group rows', req({ range: { limit: 2 }, group: { by: ['dept'], keys: [] } })],
  [
    'cursor walk with filter',
    req({ range: { limit: 2 }, filter: { column: 'salary', op: 'gte', value: 75 } }),
  ],
  [
    'cursor walk with a projection that leaves out a sort column',
    req({
      range: { limit: 3 },
      sort: [{ column: 'salary', dir: 'desc' }],
      columns: ['id', 'name'],
    }),
  ],
  // The key column is always in the row, so a walk stays correct without it in `columns`.
  [
    'cursor walk with a projection that leaves out the key',
    req({ range: { limit: 4 }, columns: ['name'] }),
  ],
]

let deep: unknown = { column: 'name', op: 'blank' }
for (let i = 0; i < LIMITS.maxFilterDepth; i++) deep = { op: 'not', node: deep }

/** The last item is the dataset, `people` when absent. */
const errorCases: [string, unknown, IssueCode, string?][] = [
  ['reject unknown column', where({ column: 'password', op: 'eq', value: 'x' }), 'unknown_column'],
  [
    'reject op not allowed',
    where({ column: 'region', op: 'contains', value: 'x' }),
    'op_not_allowed',
  ],
  ['reject value of wrong type', where({ column: 'salary', op: 'gt', value: '100' }), 'invalid'],
  [
    'reject aggregate not allowed',
    req({ aggregate: [{ column: 'dept', fn: 'max' }] }),
    'aggregate_not_allowed',
  ],
  [
    'reject sum on a string',
    req({ aggregate: [{ column: 'name', fn: 'sum' }] }),
    'aggregate_not_allowed',
  ],
  [
    'reject sort on an unknown column',
    req({ sort: [{ column: 'nope', dir: 'asc' }] }),
    'unknown_column',
  ],
  ['reject group not allowed', req({ group: { by: ['name'], keys: [] } }), 'not_groupable'],
  [
    'reject too many keys',
    req({ group: { by: ['dept'], keys: ['eng', 'west'] } }),
    'too_many_keys',
  ],
  ['reject end before start', req({ range: { start: 5, end: 1 } }), 'bad_range'],
  ['reject a page too big', req({ range: { start: 0, end: LIMITS.maxPage + 1 } }), 'bad_range'],
  ['reject a filter too deep', { ...base, filter: deep }, 'too_deep'],
  [
    'reject a list too long',
    where({
      column: 'id',
      op: 'in',
      value: Array.from({ length: LIMITS.maxList + 1 }, (_, i) => i),
    }),
    'too_long',
  ],
  ['reject an unknown key', { ...base, sql: 'DROP TABLE people' }, 'unknown_key'],
  [
    'reject a __proto__ key',
    JSON.parse(`{"__proto__":{"admin":true},${JSON.stringify(base).slice(1)}`),
    'unknown_key',
  ],
  ['reject a bad cursor', req({ range: { after: '%%%', limit: 2 } }), 'bad_cursor'],
  [
    'reject a NUL character in a string',
    where({ column: 'name', op: 'eq', value: 'a\u0000b' }),
    'bad_string',
  ],
  [
    'reject a date with year 0000',
    where({ column: 'hired', op: 'gt', value: '0000-01-01' }),
    'invalid',
  ],
  ['reject a lone surrogate', where({ column: 'name', op: 'eq', value: 'a\uD800b' }), 'bad_string'],
  [
    'reject a date that does not exist',
    where({ column: 'hired', op: 'gt', value: '2021-02-29' }),
    'invalid',
  ],
  [
    'reject a pivot with too many distinct values',
    req({ pivot: { by: ['bucket'], values: [{ column: 'id', fn: 'count' }] } }),
    'pivot_too_wide',
    'wide',
  ],
]

/**
 * The conformance suite as plain JSON. The expected values come from the reference evaluator, and
 * a test checks them against the committed `conformance/cases.v1.json`. Servers in other languages
 * read that file.
 */
export function conformanceCases(): ConformanceSuite {
  const datasets = {
    people: { columns: peopleColumns, rows: peopleRows },
    wide: { columns: wideColumns, rows: wideRows },
  }
  const dataset = 'people'
  const run = (r: RowsRequest, d: keyof typeof datasets = dataset) =>
    evaluate(r, datasets[d].rows, datasets[d].columns)
  const cases: ConformanceCase[] = [
    ...responseCases.map(([name, request]) => ({ name, dataset, request, expected: run(request) })),
    ...walkCases.map(([name, request]) => {
      const pages: Row[][] = []
      let res = run(request)
      pages.push(res.rows)
      while (res.cursor?.next) {
        res = run({
          ...request,
          range: { after: res.cursor.next, limit: (request.range as { limit: number }).limit },
        })
        pages.push(res.rows)
      }
      return { name, dataset, request, pages, count: res.count! }
    }),
    ...errorCases.map(([name, request, error, d = dataset]) => {
      const codes = errorCodes(() => run(request as RowsRequest, d as keyof typeof datasets))
      if (!codes.includes(error))
        throw new Error(`conformance case "${name}": evaluator gave ${codes.join(', ')}`)
      return { name, dataset: d, request, error }
    }),
  ]
  // A JSON round trip: plain data only, and an own `__proto__` key stays a key.
  return JSON.parse(
    JSON.stringify({
      version: 1,
      datasets,
      cases,
    }),
  ) as ConformanceSuite
}

function errorCodes(f: () => unknown): IssueCode[] {
  try {
    f()
    return []
  } catch (e) {
    if (e instanceof ProtocolValidationError) return e.errors.map(x => x.code)
    throw e
  }
}

/** A server under test: it answers a request, or rejects it with errors. */
export type ConformanceHandler = (
  request: RowsRequest,
  dataset: string,
) =>
  RowsResponse | { errors: ProtocolIssue[] } | Promise<RowsResponse | { errors: ProtocolIssue[] }>

/** Run one case. Returns the list of differences; an empty list is a pass. */
export async function checkCase(
  c: ConformanceCase,
  handler: ConformanceHandler,
): Promise<string[]> {
  const call = (r: RowsRequest) => handler(r, c.dataset)
  if ('error' in c) {
    const res = await call(c.request as RowsRequest)
    if (!('errors' in res)) return [`${c.name}: the server must reject the request`]
    return res.errors.some(e => e.code === c.error)
      ? []
      : [`${c.name}: no error with code "${c.error}"`]
  }
  if ('expected' in c) {
    const res = await call(c.request)
    return 'errors' in res
      ? [`${c.name}: unexpected errors`]
      : compareResponse(res, c.expected).map(d => `${c.name}: ${d}`)
  }
  const out: string[] = []
  const limit = (c.request.range as { limit: number }).limit
  let res = await call(c.request)
  for (let i = 0; ; i++) {
    if ('errors' in res) return [`${c.name}: unexpected errors on page ${i}`]
    if (i >= c.pages.length) return [`${c.name}: more pages than expected`]
    out.push(...diff(res.rows, c.pages[i], `page ${i}`).map(d => `${c.name}: ${d}`))
    const next = res.cursor?.next
    if (!next) {
      if (i !== c.pages.length - 1)
        out.push(`${c.name}: ${c.pages.length} pages expected, got ${i + 1}`)
      if (res.count !== c.count) out.push(`${c.name}: the last page must have count ${c.count}`)
      return out
    }
    res = await call({ ...c.request, range: { after: next, limit } })
  }
}

/**
 * Compare a response with the expected one. Rules for every port:
 * - Rows come in the same order, and each row has the same keys.
 * - Numbers match within 1e-9, relative to the larger value (or absolute below 1).
 * - Cursor values are opaque: only the presence of `next` and `prev` must match.
 * - `count`, `total`, `pivotColumns` and `cursor` are present exactly when expected.
 */
export function compareResponse(actual: RowsResponse, expected: RowsResponse): string[] {
  const out = diff(actual.rows, expected.rows, 'rows')
  for (const k of ['count', 'total', 'pivotColumns'] as const)
    out.push(...diff(actual[k], expected[k], k))
  const presence = (r: RowsResponse) =>
    r.cursor === undefined
      ? 'none'
      : `next:${r.cursor.next !== undefined} prev:${r.cursor.prev !== undefined}`
  if (presence(actual) !== presence(expected))
    out.push(`cursor: expected ${presence(expected)}, got ${presence(actual)}`)
  return out
}

function diff(a: unknown, e: unknown, path: string): string[] {
  if (isNumber(a) && isNumber(e)) {
    return Math.abs(a - e) <= 1e-9 * Math.max(1, Math.abs(a), Math.abs(e))
      ? []
      : [`${path}: expected ${e}, got ${a}`]
  }
  if (isArray(a) && isArray(e)) {
    if (a.length !== e.length) return [`${path}: expected ${e.length} items, got ${a.length}`]
    return a.flatMap((x, i) => diff(x, e[i], `${path}[${i}]`))
  }
  if (isPlainObject(a) && isPlainObject(e)) {
    const ka = Object.keys(a).sort()
    const ke = Object.keys(e).sort()
    if (ka.join('\u0000') !== ke.join('\u0000'))
      return [`${path}: expected keys ${ke.join(',')}, got ${ka.join(',')}`]
    return ke.flatMap(k => diff(a[k], e[k], `${path}.${k}`))
  }
  return a === e ? [] : [`${path}: expected ${JSON.stringify(e)}, got ${JSON.stringify(a)}`]
}
