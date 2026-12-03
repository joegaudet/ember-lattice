import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import fc from 'fast-check'
import {
  aggregateKey,
  compareResponse,
  evaluate,
  type Aggregate,
  type FilterNode,
  type RowsRequest,
  type RowsResponse,
  type Scalar,
} from '@ember-lattice/protocol'
import { createRowsHandler, type Dialect } from '../src/index'
import { load, pgAvailable, pgDb, sqliteDb, suite, type Db } from './helpers'

// Random requests over the conformance data: the SQL server must give what `evaluate()` gives.
const { columns, rows } = suite.datasets['people']!
const col = (n: string) => columns.find(c => c.name === n)!

const values = {
  number: fc.integer({ min: 45, max: 135 }),
  string: fc.constantFrom('Ann', 'bob', 'eng', 'ops', 'west', '', 'e', 'A', 'z', 'Eve'),
  boolean: fc.boolean(),
  date: fc.constantFrom(
    '2019-01-15',
    '2020-03-01',
    '2020-03-01T00:00:00Z',
    '2018-06-30T23:00:00-02:00',
  ),
}
const value = (n: string): fc.Arbitrary<Scalar> => values[col(n).type]
const leaf: fc.Arbitrary<FilterNode> = fc
  .constantFrom(...columns.flatMap(c => (c.filter ?? []).map(op => [c.name, op] as const)))
  .chain(([column, op]): fc.Arbitrary<FilterNode> => {
    if (op === 'blank' || op === 'notBlank') return fc.constant({ column, op })
    if (op === 'in' || op === 'notIn')
      return fc
        .array(value(column), { minLength: 1, maxLength: 3 })
        .map(value => ({ column, op, value }) as FilterNode)
    if (op === 'between' || op === 'inRange')
      return fc
        .tuple(value(column), value(column))
        .map(value => ({ column, op, value }) as FilterNode)
    return value(column).map(v => ({ column, op, value: v }) as FilterNode)
  })
const { tree } = fc.letrec<{ tree: FilterNode }>(tie => ({
  tree: fc.oneof(
    { depthSize: 'small', withCrossShrink: true },
    leaf,
    fc.record({
      op: fc.constantFrom('and' as const, 'or' as const),
      nodes: fc.array(tie('tree'), { minLength: 1, maxLength: 3 }),
    }),
    fc.record({ op: fc.constant('not' as const), node: tie('tree') }),
  ),
}))
const sortable = columns.filter(c => c.sort).map(c => c.name)
const sort = fc.uniqueArray(
  fc.record(
    {
      column: fc.constantFrom(...sortable),
      dir: fc.constantFrom('asc' as const, 'desc' as const),
      nulls: fc.constantFrom('first' as const, 'last' as const),
    },
    { requiredKeys: ['column', 'dir'] },
  ),
  { maxLength: 3, selector: s => s.column },
)
const aggregates = fc.uniqueArray(
  fc.constantFrom(
    ...columns.flatMap(c =>
      (c.aggregate ?? [])
        .filter(fn => (fn !== 'sum' && fn !== 'avg') || c.type === 'number')
        .map(fn => ({ column: c.name, fn }) as Aggregate),
    ),
  ),
  { maxLength: 4, selector: aggregateKey },
)
const groupKey = (n: string) => fc.option(value(n), { nil: null, freq: 4 })
const group = fc
  .uniqueArray(fc.constantFrom('dept', 'region', 'active'), { maxLength: 2 })
  .chain(by =>
    fc
      .integer({ min: 0, max: by.length })
      .chain(level => fc.tuple(...by.slice(0, level).map(groupKey)).map(keys => ({ by, keys }))),
  )
const request: fc.Arbitrary<RowsRequest> = fc.record(
  {
    v: fc.constant(1 as const),
    range: fc.oneof(
      fc.tuple(fc.nat(14), fc.nat(14)).map(([start, n]) => ({ start, end: start + n })),
      fc.integer({ min: 1, max: 5 }).map(limit => ({ limit })),
    ),
    sort,
    filter: fc.option(tree, { nil: null }),
    search: fc.constantFrom('e', 'S', '%', 'o'),
    group,
    aggregate: aggregates,
    pivot: fc.record({
      by: fc.constantFrom(['region'], ['active'], ['dept', 'active']),
      values: aggregates.filter(a => a.length > 0),
    }),
    columns: fc.uniqueArray(fc.constantFrom(...columns.map(c => c.name)), { maxLength: 3 }),
    count: fc.boolean(),
  },
  { requiredKeys: ['v', 'range', 'sort', 'filter', 'group', 'aggregate'] },
)

async function check(handler: (input: unknown) => Promise<RowsResponse>, req: RowsRequest) {
  // Walk the cursors (ours are the reference format), and step back once with `before`.
  let r = req
  for (let page = 0; page < 20; page++) {
    const actual = await handler(r)
    expect(compareResponse(actual, evaluate(r, rows, columns)), JSON.stringify(r)).toEqual([])
    const limit = 'limit' in r.range ? r.range.limit : 0
    if (page === 1 && actual.cursor?.prev) {
      const back = { ...r, range: { before: actual.cursor.prev, limit } }
      expect(
        compareResponse(await handler(back), evaluate(back, rows, columns)),
        JSON.stringify(back),
      ).toEqual([])
    }
    if (!actual.cursor?.next) return
    r = { ...r, range: { after: actual.cursor.next, limit } }
  }
}

function suiteFor(
  dialect: Dialect,
  open: () => Promise<{ db: Db; close: () => Promise<void> }>,
  runs: number,
) {
  let close: () => Promise<void>
  let handler: (input: unknown) => Promise<RowsResponse>
  beforeAll(async () => {
    const o = await open()
    close = o.close
    await load(o.db, dialect, 'people', columns, rows)
    handler = createRowsHandler({ db: o.db, table: 'people', columns, key: 'id', dialect })
  })
  afterAll(() => close())
  // Hundreds of requests, each with up to 20 pages, take 2 to 5 s alone and more under the
  // full parallel suite. The default 5 s timeout then fails a run with no mismatch.
  it('matches evaluate() on random requests', { timeout: 60_000 }, async () => {
    const prop = fc.asyncProperty(request, req => check(handler, req))
    await fc.assert(prop, { numRuns: runs })
  })
}

describe('differential: SQLite', () => {
  suiteFor(
    'sqlite',
    async () => {
      const db = sqliteDb()
      return { db, close: () => db.destroy() }
    },
    500,
  )
})

describe.skipIf(!(await pgAvailable()))('differential: Postgres', () => {
  suiteFor(
    'postgres',
    async () => {
      const p = await pgDb('differential')
      return { db: p.db, close: p.drop }
    },
    200,
  )
})
