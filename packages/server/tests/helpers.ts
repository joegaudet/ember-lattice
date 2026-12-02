import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import Database from 'better-sqlite3'
import { Kysely, PostgresDialect, SqliteDialect, sql, type LogEvent } from 'kysely'
import pg from 'pg'
import {
  ProtocolValidationError,
  type AllowList,
  type ConformanceHandler,
  type ConformanceSuite,
  type Row,
} from '@ember-lattice/protocol'
import { createRowsHandler, type Dialect } from '../src/index'

/** The tests make tables at run time, so the schema is open. */
export type Db = Kysely<Record<string, Record<string, unknown>>>

const require = createRequire(import.meta.url)
export const suite = JSON.parse(
  readFileSync(require.resolve('@ember-lattice/protocol/conformance/cases.v1.json'), 'utf8'),
) as ConformanceSuite

export function sqliteDb(log?: (e: LogEvent) => void): Db {
  return new Kysely({
    dialect: new SqliteDialect({ database: new Database(':memory:') }),
    ...(log ? { log } : {}),
  })
}

/** The admin URL of the Postgres server for the tests. The tests skip when it does not answer. */
export const PG_URL = process.env['LATTICE_TEST_PG_URL'] ?? 'postgres://localhost:5432/postgres'

/** True when the Postgres server answers. */
export async function pgAvailable(): Promise<boolean> {
  const client = new pg.Client({ connectionString: PG_URL, connectionTimeoutMillis: 1000 })
  try {
    await client.connect()
    await client.end()
    return true
  } catch {
    return false
  }
}

/** Make a fresh database `lattice_test_node_<suffix>` and connect to it in UTC. */
export async function pgDb(suffix: string): Promise<{ db: Db; drop: () => Promise<void> }> {
  const name = `lattice_test_node_${suffix}_${process.pid}`
  const admin = new pg.Client({ connectionString: PG_URL })
  await admin.connect()
  await admin.query(`DROP DATABASE IF EXISTS ${name}`)
  await admin.query(`CREATE DATABASE ${name}`)
  const url = new URL(PG_URL)
  url.pathname = `/${name}`
  // Keep `date` values as ISO text, the form the protocol uses.
  pg.types.setTypeParser(pg.types.builtins.DATE, v => v)
  const pool = new pg.Pool({ connectionString: url.toString(), options: '-c TimeZone=UTC' })
  const db: Db = new Kysely({ dialect: new PostgresDialect({ pool }) })
  return {
    db,
    drop: async () => {
      await db.destroy()
      await admin.query(`DROP DATABASE IF EXISTS ${name}`)
      await admin.end()
    },
  }
}

const SQL_TYPES: Record<Dialect, Record<string, string>> = {
  sqlite: { string: 'text', number: 'real', boolean: 'integer', date: 'text', key: 'integer' },
  postgres: { string: 'text', number: 'numeric', boolean: 'boolean', date: 'date', key: 'bigint' },
  mysql: { string: 'text', number: 'double', boolean: 'boolean', date: 'date', key: 'bigint' },
}

/** Make `table` with the allow-list columns, and insert the rows. */
export async function load(
  db: Db,
  dialect: Dialect,
  table: string,
  columns: AllowList,
  rows: readonly Row[],
): Promise<void> {
  let create = db.schema.createTable(table)
  for (const c of columns) {
    const t = SQL_TYPES[dialect][c.key ? 'key' : c.type]!
    create = create.addColumn(c.name, sql.raw(t), b => (c.key ? b.primaryKey() : b))
  }
  await create.execute()
  const toDb = (v: unknown) => (dialect === 'sqlite' && typeof v === 'boolean' ? Number(v) : v)
  await db
    .insertInto(table)
    .values(rows.map(r => Object.fromEntries(columns.map(c => [c.name, toDb(r[c.name] ?? null)]))))
    .execute()
}

/** A conformance handler over one handler per dataset. */
export async function conformanceHandler(db: Db, dialect: Dialect): Promise<ConformanceHandler> {
  const handlers = new Map<string, (input: unknown) => Promise<unknown>>()
  for (const [name, d] of Object.entries(suite.datasets)) {
    await load(db, dialect, name, d.columns, d.rows)
    const key = d.columns.find(c => c.key)!.name
    handlers.set(name, createRowsHandler({ db, table: name, columns: d.columns, key, dialect }))
  }
  return async (request, dataset) => {
    try {
      return (await handlers.get(dataset)!(request)) as Awaited<ReturnType<ConformanceHandler>>
    } catch (e) {
      if (e instanceof ProtocolValidationError) return { errors: e.errors }
      throw e
    }
  }
}
