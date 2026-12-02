// Lattice: the value cache (ADR 0019). Not ported.
import { assignTableAPIs } from '../../utils.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

export interface Table_ValueCache {
  /**
   * Forgets the cached values of one row object, or of all rows with no argument. Call it after
   * a change to a row object in place. A new row object needs no call: it is a new row version.
   */
  invalidateRowValues: (original?: unknown) => void
}

type Accessor = (original: never, index: number) => unknown

/** The cache of one column: its accessor results by row object (the row version). */
interface ColumnCache {
  rows: WeakMap<object, unknown>
}

/** For each table, the column caches by column id. A rebuilt column replaces its old cache. */
const caches = new WeakMap<object, Map<string, ColumnCache>>()

function newColumnCache(table: object, id: string): ColumnCache {
  let columns = caches.get(table)
  if (!columns) caches.set(table, (columns = new Map()))
  const cache = { rows: new WeakMap<object, unknown>() }
  columns.set(id, cache)
  return cache
}

/**
 * Feature that memoizes accessor results for each row object. The row model makes new rows when
 * the data changes, and the per-row `_valuesCache` goes with them. This cache stays: a row object
 * that did not change keeps its values, so only changed rows run their accessors again. An
 * accessor that reads the row `index` must not use the cache: the key is the row object only.
 */
export const valueCacheFeature: TableFeature = {
  constructTableAPIs: table => {
    assignTableAPIs('valueCacheFeature', table, {
      table_invalidateRowValues: {
        fn: (original?: unknown) => {
          for (const cache of caches.get(table)?.values() ?? []) {
            if (original === undefined) cache.rows = new WeakMap()
            else if (typeof original === 'object' && original !== null) cache.rows.delete(original)
          }
        },
      },
    })
  },

  initColumnInstanceData: column => {
    const target = column as { accessorFn?: Accessor }
    const cache = newColumnCache(column.table, column.id)
    let inner = target.accessorFn
    const cached: Accessor = (original, index) => {
      const row: unknown = original
      if (typeof row !== 'object' || row === null) return inner!(original, index)
      const rows = cache.rows
      const hit = rows.get(row)
      if (hit !== undefined || rows.has(row)) return hit
      const value = inner!(original, index)
      rows.set(row, value)
      return value
    }
    // A setter, so an accessor that a later feature sets (a calculated column) is cached too.
    Object.defineProperty(target, 'accessorFn', {
      configurable: true,
      enumerable: true,
      get: () => (inner ? cached : undefined),
      set: (fn: Accessor | undefined) => {
        inner = fn
      },
    })
  },
}
