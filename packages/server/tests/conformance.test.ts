import { afterAll, beforeAll, describe, expect, it } from 'vitest'
import { checkCase, type ConformanceHandler } from '@ember-lattice/protocol'
import { conformanceHandler, pgAvailable, pgDb, sqliteDb, suite, type Db } from './helpers'

describe('conformance: SQLite', () => {
  let db: Db
  let handler: ConformanceHandler
  beforeAll(async () => {
    db = sqliteDb()
    handler = await conformanceHandler(db, 'sqlite')
  })
  afterAll(() => db.destroy())

  for (const c of suite.cases) {
    it(c.name, async () => expect(await checkCase(c, handler)).toEqual([]))
  }
})

// Postgres runs when a server answers at LATTICE_TEST_PG_URL (default: localhost:5432).
describe.skipIf(!(await pgAvailable()))('conformance: Postgres', () => {
  let drop: () => Promise<void>
  let handler: ConformanceHandler
  beforeAll(async () => {
    const pg = await pgDb('conformance')
    drop = pg.drop
    handler = await conformanceHandler(pg.db, 'postgres')
  })
  afterAll(() => drop())

  for (const c of suite.cases) {
    it(c.name, async () => expect(await checkCase(c, handler)).toEqual([]))
  }
})
