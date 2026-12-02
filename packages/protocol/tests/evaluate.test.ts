import { describe, expect, it } from 'vitest'
import fc from 'fast-check'
import {
  evaluate,
  LIMITS,
  ProtocolValidationError,
  type AllowList,
  type FilterNode,
  type Row,
  type RowsRequest,
  type RowsResponse,
} from '../src/index'

const allow: AllowList = [
  { name: 'id', type: 'number', key: true, filter: ['eq', 'in'], sort: true },
  {
    name: 'name',
    type: 'string',
    filter: ['eq', 'ne', 'contains', 'startsWith', 'endsWith', 'blank', 'notBlank'],
    sort: true,
    search: true,
  },
  {
    name: 'dept',
    type: 'string',
    filter: ['eq'],
    sort: true,
    group: true,
    aggregate: ['count', 'first'],
  },
  {
    name: 'salary',
    type: 'number',
    filter: ['eq', 'ne', 'gt', 'lt', 'in', 'notIn', 'between'],
    sort: true,
    aggregate: ['sum', 'avg', 'min', 'max', 'count', 'first', 'last'],
  },
  { name: 'hired', type: 'date', filter: ['lt', 'inRange'], sort: true, aggregate: ['min', 'max'] },
  { name: 'active', type: 'boolean', filter: ['eq'], group: true },
]

const data: Row[] = [
  { id: 1, name: 'Ann', dept: 'eng', salary: 100, hired: '2020-01-10', active: true, secret: 'x' },
  {
    id: 2,
    name: 'bob',
    dept: 'eng',
    salary: null,
    hired: '2021-06-01',
    active: false,
    secret: 'x',
  },
  { id: 3, name: 'Cid', dept: 'ops', salary: 50, hired: null, active: true, secret: 'x' },
  { id: 4, name: null, dept: 'ops', salary: 70, hired: '2019-03-03', active: null, secret: 'x' },
  { id: 5, name: '', dept: null, salary: 30, hired: '2022-12-31', active: false, secret: 'x' },
]

const base: RowsRequest = {
  v: 1,
  range: { start: 0, end: 100 },
  sort: [],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}

const run = (req: Partial<RowsRequest>, rows: Row[] = data) =>
  evaluate({ ...base, ...req }, rows, allow)
const ids = (req: Partial<RowsRequest>) => run(req).rows.map(r => r['id'])
const where = (filter: FilterNode) => ids({ filter })

describe('evaluate: filter (SQL three-valued logic)', () => {
  it('ne, notIn and not exclude nulls', () => {
    expect(where({ column: 'salary', op: 'ne', value: 100 })).toEqual([3, 4, 5])
    expect(where({ column: 'salary', op: 'notIn', value: [50] })).toEqual([1, 4, 5])
    expect(where({ op: 'not', node: { column: 'salary', op: 'eq', value: 100 } })).toEqual([
      3, 4, 5,
    ])
    const either: FilterNode = {
      op: 'or',
      nodes: [
        { column: 'salary', op: 'eq', value: 100 },
        { column: 'salary', op: 'ne', value: 100 },
      ],
    }
    expect(where(either)).toEqual([1, 3, 4, 5])
    expect(where({ op: 'not', node: either })).toEqual([])
  })

  it('blank matches null and the empty string', () => {
    expect(where({ column: 'name', op: 'blank' })).toEqual([4, 5])
    expect(where({ column: 'name', op: 'notBlank' })).toEqual([1, 2, 3])
    expect(where({ op: 'not', node: { column: 'name', op: 'blank' } })).toEqual([1, 2, 3])
  })

  it('text ops ignore case; eq does not', () => {
    expect(where({ column: 'name', op: 'contains', value: '_' })).toEqual([])
    expect(where({ column: 'name', op: 'startsWith', value: '%' })).toEqual([])
    expect(ids({ search: '%' })).toEqual([])
    expect(where({ column: 'name', op: 'contains', value: 'B' })).toEqual([2])
    expect(where({ column: 'name', op: 'startsWith', value: 'c' })).toEqual([3])
    expect(where({ column: 'name', op: 'endsWith', value: 'NN' })).toEqual([1])
    expect(where({ column: 'name', op: 'eq', value: 'ann' })).toEqual([])
  })

  it('between is inclusive; inRange is half-open on dates', () => {
    expect(where({ column: 'salary', op: 'between', value: [50, 70] })).toEqual([3, 4])
    expect(where({ column: 'hired', op: 'inRange', value: ['2020-01-10', '2021-06-01'] })).toEqual([
      1,
    ])
    expect(where({ column: 'hired', op: 'lt', value: '2020-06-01T00:00:00Z' })).toEqual([1, 4])
  })

  it('in, eq on booleans, and', () => {
    expect(where({ column: 'id', op: 'in', value: [1, 3] })).toEqual([1, 3])
    expect(where({ column: 'active', op: 'eq', value: false })).toEqual([2, 5])
    expect(
      where({
        op: 'and',
        nodes: [
          { column: 'active', op: 'eq', value: false },
          { column: 'salary', op: 'gt', value: 10 },
        ],
      }),
    ).toEqual([5])
  })

  it('quick search looks in search columns only, ignoring case', () => {
    expect(ids({ search: 'AN' })).toEqual([1])
    expect(ids({ search: 'eng' })).toEqual([])
    expect(ids({ search: '' })).toEqual([1, 2, 3, 4, 5])
  })
})

describe('evaluate: sort', () => {
  it('puts nulls last by default, in both directions', () => {
    expect(ids({ sort: [{ column: 'salary', dir: 'asc' }] })).toEqual([5, 3, 4, 1, 2])
    expect(ids({ sort: [{ column: 'salary', dir: 'desc' }] })).toEqual([1, 4, 3, 5, 2])
    expect(ids({ sort: [{ column: 'salary', dir: 'desc', nulls: 'first' }] })).toEqual([
      2, 1, 4, 3, 5,
    ])
    expect(ids({ sort: [{ column: 'salary', dir: 'asc', nulls: 'first' }] })).toEqual([
      2, 5, 3, 4, 1,
    ])
  })

  it('orders strings by code unit and breaks ties by the key', () => {
    expect(ids({ sort: [{ column: 'name', dir: 'asc' }] })).toEqual([5, 1, 3, 2, 4])
    expect(ids({ sort: [{ column: 'dept', dir: 'desc' }] })).toEqual([3, 4, 1, 2, 5])
  })

  it('orders dates by time', () => {
    expect(ids({ sort: [{ column: 'hired', dir: 'asc' }] })).toEqual([4, 1, 2, 5, 3])
  })
})

describe('evaluate: rows', () => {
  it('sends only allow-listed columns, and the projection plus the key', () => {
    expect(run({ range: { start: 0, end: 1 } }).rows).toEqual([
      { id: 1, name: 'Ann', dept: 'eng', salary: 100, hired: '2020-01-10', active: true },
    ])
    expect(run({ range: { start: 0, end: 1 }, columns: ['name'] }).rows).toEqual([
      { id: 1, name: 'Ann' },
    ])
  })

  it('fills a missing field with null', () => {
    expect(run({ columns: ['name'] }, [{ id: 9 }]).rows).toEqual([{ id: 9, name: null }])
  })
})

describe('evaluate: groups and aggregates', () => {
  const agg = [
    { column: 'salary', fn: 'sum' as const },
    { column: 'salary', fn: 'count' as const },
    { column: 'salary', fn: 'avg' as const },
  ]

  it('returns group rows with aggregates, the child count and the grand total', () => {
    expect(run({ group: { by: ['dept'], keys: [] }, aggregate: agg })).toEqual({
      rows: [
        { dept: 'eng', 'sum(salary)': 100, 'count(salary)': 1, 'avg(salary)': 100, $count: 2 },
        { dept: 'ops', 'sum(salary)': 120, 'count(salary)': 2, 'avg(salary)': 60, $count: 2 },
        { dept: null, 'sum(salary)': 30, 'count(salary)': 1, 'avg(salary)': 30, $count: 1 },
      ],
      count: 3,
      total: { 'sum(salary)': 250, 'count(salary)': 4, 'avg(salary)': 62.5 },
    })
  })

  it('sorts groups by the group column when the sort names it', () => {
    const r = run({
      group: { by: ['dept'], keys: [] },
      sort: [{ column: 'dept', dir: 'desc', nulls: 'first' }],
    })
    expect(r.rows.map(x => x['dept'])).toEqual([null, 'ops', 'eng'])
  })

  it('gives null for sum, avg and min over no values, and 0 for count', () => {
    const r = run({
      filter: { column: 'id', op: 'eq', value: 2 },
      aggregate: [...agg, { column: 'salary', fn: 'min' }],
    })
    expect(r.total).toEqual({
      'sum(salary)': null,
      'count(salary)': 0,
      'avg(salary)': null,
      'min(salary)': null,
    })
  })

  it('first and last follow the sort', () => {
    const fl = [
      { column: 'salary', fn: 'first' as const },
      { column: 'salary', fn: 'last' as const, as: 'lastSalary' },
    ]
    expect(run({ aggregate: fl }).total).toEqual({ 'first(salary)': 100, lastSalary: 30 })
    expect(
      run({ aggregate: fl, sort: [{ column: 'salary', dir: 'desc', nulls: 'first' }] }).total,
    ).toEqual({
      'first(salary)': null,
      lastSalary: 30,
    })
  })

  it('min and max on dates', () => {
    const r = run({
      aggregate: [
        { column: 'hired', fn: 'min' },
        { column: 'hired', fn: 'max' },
      ],
    })
    expect(r.total).toEqual({ 'min(hired)': '2019-03-03', 'max(hired)': '2022-12-31' })
  })

  it('returns leaf rows under the group keys, null keys included', () => {
    expect(ids({ group: { by: ['dept'], keys: ['ops'] } })).toEqual([3, 4])
    expect(ids({ group: { by: ['dept'], keys: [null] } })).toEqual([5])
  })

  it('returns the next group level under the keys', () => {
    expect(run({ group: { by: ['dept', 'active'], keys: ['eng'] } }).rows).toEqual([
      { active: false, $count: 1 },
      { active: true, $count: 1 },
    ])
  })
})

describe('evaluate: pivot', () => {
  it('makes one column per pivot key and value, sorted, with cells in each group row', () => {
    const r = run({
      group: { by: ['dept'], keys: [] },
      pivot: { by: ['active'], values: [{ column: 'salary', fn: 'sum' }] },
    })
    const f = (k: boolean | null) => JSON.stringify([k, 'sum(salary)'])
    expect(r.pivotColumns).toEqual([
      { field: f(false), keys: [false], value: 'sum(salary)' },
      { field: f(true), keys: [true], value: 'sum(salary)' },
      { field: f(null), keys: [null], value: 'sum(salary)' },
    ])
    expect(r.rows).toEqual([
      { dept: 'eng', $count: 2, [f(false)]: null, [f(true)]: 100, [f(null)]: null },
      { dept: 'ops', $count: 2, [f(false)]: null, [f(true)]: 50, [f(null)]: 70 },
      { dept: null, $count: 1, [f(false)]: 30, [f(true)]: null, [f(null)]: null },
    ])
  })

  it('returns one aggregate row at the leaf level', () => {
    const r = run({ pivot: { by: ['dept'], values: [{ column: 'salary', fn: 'count' }] } })
    expect(r.rows).toEqual([
      {
        $count: 5,
        [JSON.stringify(['eng', 'count(salary)'])]: 1,
        [JSON.stringify(['ops', 'count(salary)'])]: 2,
        [JSON.stringify([null, 'count(salary)'])]: 1,
      },
    ])
  })

  it('rejects more distinct pivot values than LIMITS.maxPivotValues', () => {
    const wide = (n: number) => Array.from({ length: n }, (_, i) => ({ id: i, dept: `d${i}` }))
    const pivot = { by: ['dept'], values: [{ column: 'salary', fn: 'sum' as const }] }
    expect(run({ pivot }, wide(LIMITS.maxPivotValues)).pivotColumns).toHaveLength(
      LIMITS.maxPivotValues,
    )
    let err: unknown
    try {
      run({ pivot }, wide(LIMITS.maxPivotValues + 1))
    } catch (e) {
      err = e
    }
    expect(err).toBeInstanceOf(ProtocolValidationError)
    expect((err as ProtocolValidationError).errors).toEqual([
      { path: 'pivot', code: 'pivot_too_wide', message: expect.any(String) },
    ])
    // The filter runs first: only the distinct values in the scope count.
    const filter: FilterNode = { column: 'id', op: 'in', value: [1, 2] }
    expect(run({ pivot, filter }, wide(LIMITS.maxPivotValues + 1)).pivotColumns).toHaveLength(2)
  })

  it('cannot pollute a prototype through a pivot key', () => {
    const rows = [{ id: 1, dept: '__proto__', salary: 1 }]
    const r = run({ pivot: { by: ['dept'], values: [{ column: 'salary', fn: 'sum' }] } }, rows)
    expect(Object.getPrototypeOf(r.rows[0])).toBe(Object.prototype)
    expect(({} as Row)['polluted']).toBeUndefined()
  })
})

describe('evaluate: paging', () => {
  it('slices offset ranges and sends count on the last page or when asked', () => {
    expect(run({ range: { start: 1, end: 3 } })).toEqual({ rows: [data[1], data[2]].map(strip) })
    expect(run({ range: { start: 1, end: 3 }, count: true }).count).toBe(5)
    expect(run({ range: { start: 3, end: 10 } }).count).toBe(5)
  })

  it('walks cursors forward and back', () => {
    const p1 = run({ range: { limit: 2 } })
    expect(p1.rows.map(r => r['id'])).toEqual([1, 2])
    expect(p1.cursor?.prev).toBeUndefined()
    expect(p1.count).toBeUndefined()
    const p2 = run({ range: { after: p1.cursor!.next!, limit: 2 } })
    expect(p2.rows.map(r => r['id'])).toEqual([3, 4])
    const p3 = run({ range: { after: p2.cursor!.next!, limit: 2 } })
    expect(p3.rows.map(r => r['id'])).toEqual([5])
    expect(p3.cursor).toEqual({ prev: expect.any(String) })
    expect(p3.count).toBe(5)
    const back = run({ range: { before: p3.cursor!.prev!, limit: 2 } })
    expect(back.rows.map(r => r['id'])).toEqual([3, 4])
  })

  it('builds the cursor from the row before projection', () => {
    const sort: RowsRequest['sort'] = [{ column: 'salary', dir: 'desc' }]
    const walk = (columns?: string[]) => {
      const out: unknown[] = []
      const more = columns ? { columns } : {}
      let res = run({ range: { limit: 2 }, sort, ...more })
      // A cap of 10 pages, so a cursor that does not move fails and does not hang.
      for (let i = 0; i < 10; i++) {
        out.push(...res.rows.map(r => r['id']))
        if (!res.cursor?.next) break
        res = run({ range: { after: res.cursor.next, limit: 2 }, sort, ...more })
      }
      return out
    }
    expect(walk(['name'])).toEqual(walk())
    expect(run({ columns: ['name'], range: { limit: 1 } }).rows).toEqual([{ id: 1, name: 'Ann' }])
  })

  it('keeps its place when the cursor row is gone', () => {
    const p1 = run({ range: { limit: 2 }, sort: [{ column: 'salary', dir: 'asc' }] })
    expect(p1.rows.map(r => r['id'])).toEqual([5, 3])
    const rest = run(
      { range: { after: p1.cursor!.next!, limit: 9 }, sort: [{ column: 'salary', dir: 'asc' }] },
      [data[0]!, data[1]!, data[3]!],
    )
    expect(rest.rows.map(r => r['id'])).toEqual([4, 1, 2])
  })

  it('rejects a bad cursor and an invalid request', () => {
    expect(() => run({ range: { after: 'not json', limit: 2 } })).toThrow(ProtocolValidationError)
    expect(() => run({ range: { after: '[1,2,3]', limit: 2 } })).toThrow(/bad_cursor|cursor/)
    expect(() => run({ sort: [{ column: 'secret', dir: 'asc' }] })).toThrow(ProtocolValidationError)
  })
})

function strip(r: Row | undefined): Row {
  const { secret: _secret, ...rest } = r!
  return rest
}

describe('evaluate: properties', () => {
  const rowArb = fc.record({
    name: fc.option(fc.constantFrom('a', 'b', 'C', ''), { nil: null }),
    dept: fc.option(fc.constantFrom('eng', 'ops', 'hr'), { nil: null }),
    salary: fc.option(fc.integer({ min: -5, max: 5 }), { nil: null }),
    active: fc.option(fc.boolean(), { nil: null }),
  })
  const rowsArb = fc
    .array(rowArb, { maxLength: 40 })
    .map(rs => rs.map((r, i) => ({ id: i + 1, hired: null, ...r }) as Row))
  const sortArb = fc.array(
    fc.record({
      column: fc.constantFrom('name', 'dept', 'salary'),
      dir: fc.constantFrom('asc' as const, 'desc' as const),
      nulls: fc.constantFrom('first' as const, 'last' as const),
    }),
    { maxLength: 3 },
  )
  const filterArb: fc.Arbitrary<FilterNode | null> = fc.option(
    fc.oneof(
      fc.record({
        column: fc.constant('salary'),
        op: fc.constant('gt' as const),
        value: fc.integer({ min: -5, max: 5 }),
      }),
      fc.record({ column: fc.constant('name'), op: fc.constant('blank' as const) }),
      fc.record({
        column: fc.constant('dept'),
        op: fc.constant('eq' as const),
        value: fc.constantFrom('eng', 'ops'),
      }),
    ),
    { nil: null },
  )
  const all = (rows: Row[], req: Partial<RowsRequest>) =>
    evaluate({ ...base, ...req, range: { start: 0, end: 10_000 } }, rows, allow)

  it('offset pages concatenate to the full result', () => {
    fc.assert(
      fc.property(
        rowsArb,
        sortArb,
        filterArb,
        fc.integer({ min: 1, max: 7 }),
        (rows, sort, filter, size) => {
          const full = all(rows, { sort, filter }).rows
          const pages: Row[] = []
          for (let start = 0; start < full.length; start += size) {
            pages.push(...run({ sort, filter, range: { start, end: start + size } }, rows).rows)
          }
          expect(pages).toEqual(full)
        },
      ),
    )
  })

  it('cursor pages concatenate to the full result, forward and back', () => {
    fc.assert(
      fc.property(
        rowsArb,
        sortArb,
        filterArb,
        fc.integer({ min: 1, max: 7 }),
        (rows, sort, filter, limit) => {
          const full = all(rows, { sort, filter }).rows
          const pages: Row[] = []
          let res: RowsResponse = run({ sort, filter, range: { limit } }, rows)
          pages.push(...res.rows)
          while (res.cursor?.next) {
            res = run({ sort, filter, range: { after: res.cursor.next, limit } }, rows)
            pages.push(...res.rows)
          }
          expect(pages).toEqual(full)
          expect(res.count).toBe(full.length)
          const back: Row[] = [...res.rows]
          while (res.cursor?.prev) {
            res = run({ sort, filter, range: { before: res.cursor.prev, limit } }, rows)
            back.unshift(...res.rows)
          }
          expect(back).toEqual(full)
        },
      ),
    )
  })

  it('sort is stable: rows that tie on the sort keep their key order', () => {
    fc.assert(
      fc.property(rowsArb, sortArb, (rows, sort) => {
        const out = all(rows, { sort }).rows
        expect(out.map(r => r['id']).sort((a, b) => (a as number) - (b as number))).toEqual(
          rows.map(r => r['id']),
        )
        for (let i = 1; i < out.length; i++) {
          const a = out[i - 1]!
          const b = out[i]!
          if (sort.every(s => a[s.column] === b[s.column]))
            expect(a['id'] as number).toBeLessThan(b['id'] as number)
        }
      }),
    )
  })

  it('group counts sum to the filtered count', () => {
    fc.assert(
      fc.property(rowsArb, filterArb, fc.constantFrom('dept', 'active'), (rows, filter, by) => {
        const n = all(rows, { filter, count: true }).count
        const groups = all(rows, { filter, group: { by: [by], keys: [] } }).rows
        expect(groups.reduce((s, g) => s + (g['$count'] as number), 0)).toBe(n)
        for (const g of groups) {
          expect(
            all(rows, { filter, group: { by: [by], keys: [g[by] as string] }, count: true }).count,
          ).toBe(g['$count'])
        }
      }),
    )
  })
})
