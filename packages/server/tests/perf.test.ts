import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { sql } from 'kysely'
import type { AllowList, RowsRequest, RowsResponse } from '@ember-lattice/protocol'
import { createRowsHandler } from '../src/index'
import { pgAvailable, pgDb, type Db } from './helpers'

// A smoke test, not a gate: LATTICE_PERF=1 runs it on the Postgres of LATTICE_TEST_PG_URL.
const N = 1_000_000
const columns: AllowList = [
  { name: 'id', type: 'number', sort: true, filter: ['gt'] },
  { name: 'dept', type: 'string', sort: true, group: true },
  { name: 'salary', type: 'number', sort: true, aggregate: ['sum'] },
]
const base: RowsRequest = {
  v: 1,
  range: { limit: 100 },
  sort: [],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}

describe.skipIf(process.env['LATTICE_PERF'] !== '1' || !(await pgAvailable()))(
  'perf: Postgres, 1M rows',
  () => {
    let db: Db
    let drop: () => Promise<void>
    let handler: (input: unknown) => Promise<RowsResponse>
    beforeAll(async () => {
      ;({ db, drop } = await pgDb('perf'))
      await sql`create table big (id bigint primary key, dept text, salary numeric)`.execute(db)
      await sql`insert into big select i, 'd' || (i % 20), (i::bigint * 7919) % 100000 from generate_series(1, ${N}) i`.execute(
        db,
      )
      await sql`analyze big`.execute(db)
      handler = createRowsHandler({ db, table: 'big', columns, key: 'id', dialect: 'postgres' })
    }, 120_000)
    afterAll(() => drop())

    const time = async (label: string, req: RowsRequest) => {
      await handler(req)
      const t = performance.now()
      const res = await handler(req)
      console.log(`${label}: ${(performance.now() - t).toFixed(1)} ms`)
      return res
    }

    it('groups by one column with sum', async () => {
      const res = await time('group by dept, sum(salary)', {
        ...base,
        range: { start: 0, end: 100 },
        group: { by: ['dept'], keys: [] },
        aggregate: [{ column: 'salary', fn: 'sum' }],
      })
      expect(res.rows).toHaveLength(20)
    })

    it('reads a deep keyset page, and the same page by offset', async () => {
      const keyset = await time('keyset page after id 900000', {
        ...base,
        range: { after: '[900000]', limit: 100 },
      })
      expect(keyset.rows[0]!['id']).toBe(900001)
      const offset = await time('offset page at 900000', {
        ...base,
        range: { start: 900000, end: 900100 },
      })
      expect(offset.rows[0]!['id']).toBe(900001)
    })
  },
)
