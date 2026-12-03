// fast-check generators for a valid `GridState`, with JSON-safe values only.
import fc from 'fast-check'
import { SCHEMA_VERSION } from '../src/index.ts'
import type { GridState } from '../src/index.ts'
import { COLUMNS } from './fixtures.ts'

const column = fc.constantFrom(...COLUMNS)
const rowId = fc.constantFrom('r0', 'r1', 'r2')
const columns = fc.uniqueArray(column, { maxLength: COLUMNS.length })
const flags = (key: fc.Arbitrary<string>) => fc.dictionary(key, fc.boolean(), { maxKeys: 4 })

export const gridStateArb: fc.Arbitrary<GridState> = fc
  .record(
    {
      columnOrder: columns,
      columnPinning: fc.record({ start: columns, end: columns }),
      columnSizing: fc.dictionary(column, fc.integer({ min: 20, max: 800 }), { maxKeys: 4 }),
      columnVisibility: flags(column),
      sorting: fc.uniqueArray(fc.record({ id: column, desc: fc.boolean() }), {
        selector: s => s.id,
        maxLength: 3,
      }),
      columnFilters: fc.uniqueArray(
        fc.record({ id: column, value: fc.oneof(fc.string({ minLength: 1 }), fc.integer()) }),
        { selector: f => f.id, maxLength: 3 },
      ),
      globalFilter: fc.string({ minLength: 1 }),
      grouping: columns,
      expanded: fc.oneof(fc.constant(true as const), flags(rowId)),
      rowSelection: fc.dictionary(rowId, fc.constant(true as const), { maxKeys: 3 }),
      pagination: fc.record({
        pageIndex: fc.integer({ min: 0, max: 50 }),
        pageSize: fc.integer({ min: 1, max: 500 }),
      }),
    },
    { requiredKeys: [] },
  )
  .map(state => ({ v: SCHEMA_VERSION, ...state }))
