// The client pivot in the grid: `pivotView(table)` gives the table for `<LatticeGrid @table>`. In
// pivot mode it is a table of the pivot result (`getPivotResult()`): a column for each row group,
// then the pivot header groups and value columns. Out of pivot mode it is the table itself.
import {
  constructTable,
  createExpandedRowModel,
  emberReactivityBindings,
  rowExpandingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef, PivotColumnDef, PivotResult, PivotRow } from '@ember-lattice/core'
import { headerText } from './types.ts'
import type { UiTable } from './types.ts'

const pivotFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  rowExpandingFeature,
  expandedRowModel: createExpandedRowModel(),
})

/** A table with the client pivot feature (`columnPivotingFeature`). */
export interface PivotSource extends UiTable {
  getPivotResult?(): PivotResult | undefined
}

type PivotColumn = ColumnDef<typeof pivotFeatures, PivotRow>

const toDef = (def: PivotColumnDef): PivotColumn =>
  def.columns
    ? { id: def.id, header: def.header, columns: def.columns.map(toDef) }
    : { id: def.id, header: def.header, accessorFn: def.accessorFn! }

function makePivotTable(source: PivotSource, result: PivotResult) {
  const groups: PivotColumn[] = (source.atoms.grouping?.get() ?? []).map(id => {
    const column = source.getColumn?.(id)
    return {
      id,
      header: column ? headerText(column) : id,
      accessorFn: (row: PivotRow) => row[id],
    }
  })
  return constructTable({
    features: pivotFeatures,
    columns: [...groups, ...result.columnDefs.map(toDef)],
    data: result.rows,
    getSubRows: (row: PivotRow) => row['subRows'] as PivotRow[] | undefined,
    // The deeper group levels show under their group.
    initialState: { expanded: true },
  })
}

export type PivotTable = ReturnType<typeof makePivotTable>

// One table for each result: the engine gives the same result object until its inputs change.
const tables = new WeakMap<PivotResult, PivotTable>()

/** The table that the grid shows: the pivot result table in pivot mode, else `table`. */
export function pivotView<T extends PivotSource>(table: T): T | PivotTable {
  const result = table.getPivotResult?.()
  if (!result) return table
  let view = tables.get(result)
  if (!view) tables.set(result, (view = makePivotTable(table, result)))
  return view
}
