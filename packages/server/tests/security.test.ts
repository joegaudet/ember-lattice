import { beforeEach, describe, expect, it } from 'vitest'
import { LIMITS, ProtocolValidationError, type RowsRequest } from '@ember-lattice/protocol'
import { createRowsHandler } from '../src/index'
import { load, sqliteDb, suite, type Db } from './helpers'

const { columns, rows } = suite.datasets['people']!
const base: RowsRequest = {
  v: 1,
  range: { start: 0, end: 100 },
  sort: [],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}
const MARK = `x'); DROP TABLE people; -- "evil" \\ % _`

let db: Db
let queries: { sql: string; parameters: readonly unknown[] }[]
let handler: (input: unknown) => Promise<unknown>

beforeEach(async () => {
  queries = []
  db = sqliteDb(e => {
    if (e.level === 'query') queries.push({ sql: e.query.sql, parameters: e.query.parameters })
  })
  await load(db, 'sqlite', 'people', columns, rows)
  queries = []
  handler = createRowsHandler({ db, table: 'people', columns, key: 'id', dialect: 'sqlite' })
})

async function codes(input: unknown): Promise<string[]> {
  try {
    await handler(input)
  } catch (e) {
    if (e instanceof ProtocolValidationError) return e.errors.map(x => x.code)
    throw e
  }
  return []
}

async function tableIntact() {
  const r = await db.selectFrom('people').select(db.fn.countAll().as('n')).executeTakeFirst()
  expect(Number(r!['n'])).toBe(rows.length)
}

describe('the parser rejects hostile names before any SQL', () => {
  const evil = 'name; DROP TABLE people'
  it.each([
    ['filter', { ...base, filter: { column: evil, op: 'eq', value: 'x' } }],
    ['sort', { ...base, sort: [{ column: evil, dir: 'asc' }] }],
    ['group', { ...base, group: { by: [evil], keys: [] } }],
    ['aggregate', { ...base, aggregate: [{ column: evil, fn: 'count' }] }],
    ['projection', { ...base, columns: [evil] }],
    ['pivot', { ...base, pivot: { by: [evil], values: [] } }],
  ])('a column name in %s', async (_, input) => {
    expect(await codes(input)).toContain('unknown_column')
    expect(queries).toEqual([])
  })

  it('an unknown op, a sort direction and an aggregate fn', async () => {
    expect(await codes({ ...base, filter: { column: 'id', op: '= 1 OR 1', value: 1 } })).toContain(
      'invalid',
    )
    expect(await codes({ ...base, sort: [{ column: 'id', dir: 'asc; DROP' }] })).toContain(
      'invalid',
    )
    expect(
      await codes({ ...base, aggregate: [{ column: 'salary', fn: 'sum) FROM people; --' }] }),
    ).toContain('invalid')
    expect(queries).toEqual([])
  })

  it('an aggregate alias that is not an identifier', async () => {
    const as = 'x" FROM people; --'
    expect(await codes({ ...base, aggregate: [{ column: 'salary', fn: 'sum', as }] })).toContain(
      'invalid',
    )
  })
})

describe('client values are bound parameters, never SQL text', () => {
  const requests: [string, unknown][] = [
    ['eq', { ...base, filter: { column: 'name', op: 'eq', value: MARK } }],
    ['contains', { ...base, filter: { column: 'name', op: 'contains', value: MARK } }],
    ['startsWith', { ...base, filter: { column: 'name', op: 'startsWith', value: MARK } }],
    ['in', { ...base, filter: { column: 'dept', op: 'in', value: [MARK, `${MARK}2`] } }],
    ['search', { ...base, search: MARK }],
    ['group key', { ...base, group: { by: ['dept', 'region'], keys: [MARK] } }],
    [
      'cursor',
      {
        ...base,
        range: { after: JSON.stringify([MARK, 1]), limit: 2 },
        sort: [{ column: 'name', dir: 'asc' }],
      },
    ],
    [
      'pivot and aggregate alias',
      {
        ...base,
        group: { by: ['dept'], keys: [] },
        aggregate: [{ column: 'salary', fn: 'sum', as: 'zz_alias_marker' }],
        pivot: { by: ['region'], values: [{ column: 'salary', fn: 'max', as: 'zz_pivot_marker' }] },
      },
    ],
  ]

  it.each(requests)('%s', async (_, input) => {
    await handler(input)
    expect(queries.length).toBeGreaterThan(0)
    for (const q of queries) {
      expect(q.sql).not.toContain('DROP')
      expect(q.sql).not.toContain('evil')
      expect(q.sql).not.toContain('zz_')
    }
    await tableIntact()
  })

  it('binds the value as one parameter', async () => {
    await handler({ ...base, filter: { column: 'name', op: 'eq', value: MARK } })
    expect(queries.some(q => q.parameters.includes(MARK))).toBe(true)
  })

  it('a hostile value matches as plain text', async () => {
    const res = (await handler({
      ...base,
      filter: { column: 'name', op: 'contains', value: "' OR 1=1 --" },
    })) as { rows: unknown[] }
    expect(res.rows).toEqual([])
  })
})

describe('cursors are checked against the sort column types', () => {
  const at = (after: string) => ({
    ...base,
    range: { after, limit: 2 },
    sort: [{ column: 'name', dir: 'asc' }],
  })
  it.each([
    ['not JSON', 'DROP TABLE people'],
    ['not an array', '{"__proto__":{"admin":true}}'],
    ['wrong length', '["Ann"]'],
    ['wrong type for the key', '["Ann","1; DROP TABLE people"]'],
    ['a null key', '["Ann",null]'],
    ['a nested value', '[["Ann"],1]'],
  ])('rejects a cursor that is %s', async (_, cursor) => {
    expect(await codes(at(cursor))).toEqual(['bad_cursor'])
    expect(queries).toEqual([])
    expect(({} as Record<string, unknown>)['admin']).toBeUndefined()
  })
  it('rejects a cursor value that is not a date for a date sort', async () => {
    const input = {
      ...base,
      range: { after: '["not-a-date",1]', limit: 2 },
      sort: [{ column: 'hired', dir: 'asc' }],
    }
    expect(await codes(input)).toEqual(['bad_cursor'])
    expect(queries).toEqual([])
  })
})

describe('U+0000', () => {
  it.each([
    ['a value', { ...base, filter: { column: 'name', op: 'eq', value: 'a\u0000b' } }],
    ['search', { ...base, search: '\u0000' }],
    ['a cursor', { ...base, range: { after: '[1]\u0000', limit: 2 } }],
    ['a group key', { ...base, group: { by: ['dept'], keys: ['\u0000'] } }],
  ])('rejects NUL in %s before any SQL', async (_, input) => {
    expect(await codes(input)).toContain('bad_string')
    expect(queries).toEqual([])
  })
})

describe('limits', () => {
  it('binds 1000 values in one list', async () => {
    const value = Array.from({ length: LIMITS.maxList }, (_, i) => i)
    const res = (await handler({ ...base, filter: { column: 'id', op: 'in', value } })) as {
      rows: unknown[]
    }
    expect(res.rows).toHaveLength(rows.length)
    expect(queries[0]!.parameters.length).toBeGreaterThanOrEqual(LIMITS.maxList)
  })

  it('rejects a list too long, a filter too deep, and too many nodes', async () => {
    const big = Array.from({ length: LIMITS.maxList + 1 }, (_, i) => i)
    expect(await codes({ ...base, filter: { column: 'id', op: 'in', value: big } })).toContain(
      'too_long',
    )
    let deep: unknown = { column: 'name', op: 'blank' }
    for (let i = 0; i < 10_000; i++) deep = { op: 'not', node: deep }
    expect(await codes({ ...base, filter: deep })).toContain('too_deep')
    const wide = {
      op: 'or',
      nodes: Array.from({ length: LIMITS.maxFilterNodes }, () => ({ column: 'name', op: 'blank' })),
    }
    expect(await codes({ ...base, filter: wide })).toContain('too_long')
    expect(queries).toEqual([])
  })
})

describe('prototype keys', () => {
  it('rejects __proto__ and constructor keys in the request', async () => {
    const proto = JSON.parse(`{"__proto__":{"admin":true},${JSON.stringify(base).slice(1)}`)
    expect(await codes(proto)).toContain('unknown_key')
    expect(
      await codes({ ...base, aggregate: [{ column: 'salary', fn: 'sum', as: '__proto__' }] }),
    ).toContain('invalid')
    expect(({} as Record<string, unknown>)['admin']).toBeUndefined()
  })

  it('rejects an allow-list that names a prototype key or a bad identifier', () => {
    const make = (name: string) => () =>
      createRowsHandler({
        db,
        table: 'people',
        columns: [{ name, type: 'string' }, ...columns],
        key: 'id',
        dialect: 'sqlite',
      })
    expect(make('__proto__')).toThrow(/bad column name/)
    expect(make('a"b')).toThrow(/bad column name/)
    expect(() =>
      createRowsHandler({ db, table: 'people', columns, key: 'nope', dialect: 'sqlite' }),
    ).toThrow(/key/)
  })
})
