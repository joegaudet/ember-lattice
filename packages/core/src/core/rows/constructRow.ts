// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/core/rows/constructRow.ts @ 9.3.1.
import { makeObjectMap } from '../../utils.ts'
import type { Table_Internal } from '../../types/Table.ts'
import type { RowData } from '../../types/type-utils.ts'
import type { TableFeatures } from '../../types/TableFeatures.ts'
import type { Row } from '../../types/Row.ts'
import type { Row_CoreProperties } from './coreRowsFeature.types.ts'

/**
 * Creates or retrieves the row prototype for a table.
 * The prototype is cached on the table and shared by all row instances.
 */
function getRowPrototype<TFeatures extends TableFeatures, TData extends RowData>(
  table: Table_Internal<TFeatures, TData>,
): object {
  if (!table._rowPrototype) {
    table._rowPrototype = { table }
    const features = Object.values(table._features)
    for (let i = 0; i < features.length; i++) {
      features[i]!.assignRowPrototype?.(table._rowPrototype, table)
    }
  }
  return table._rowPrototype
}

/**
 * Constructs a row instance from normalized table internals.
 *
 * This wires core properties, feature prototype APIs, and instance data used by table rendering and row-model operations.
 */
export const constructRow = <TFeatures extends TableFeatures, TData extends RowData>(
  table: Table_Internal<TFeatures, TData>,
  id: string,
  original: TData,
  rowIndex: number,
  depth: number,
  subRows?: Array<Row<TFeatures, TData>>,
  parentId?: string,
): Row<TFeatures, TData> => {
  // Create row with shared prototype for memory efficiency
  const rowPrototype = getRowPrototype(table)
  const row = Object.create(rowPrototype) as Row_CoreProperties<TFeatures, TData>

  // Only assign instance-specific properties
  row._displayIndexCache = -1
  row._uniqueValuesCache = makeObjectMap()
  row._valuesCache = makeObjectMap()
  row.depth = depth
  row.id = id
  row.index = rowIndex
  row.original = original
  row.parentId = parentId
  row.subRows = subRows ?? []

  // Initialize instance-specific data (e.g., caches) for features that need it
  const initFns = table._rowInstanceInitFns
  for (let i = 0; i < initFns.length; i++) {
    initFns[i]!(row as Row<TFeatures, TData>)
  }

  return row as Row<TFeatures, TData>
}
