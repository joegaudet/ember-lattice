// The row group, value and pivot state of the columns panel. It has the shape of the wire request
// (`IServerSideGetRowsRequest`), so a server row model sends it as it is, and `fromAgGrid` makes
// the Lattice request from it. The client engine gets it through `applyPivotState`.
import { AGGREGATE_FNS } from '@ember-lattice/protocol'
import type { ColumnVO, IServerSideGetRowsRequest } from '@ember-lattice/protocol'
import { headerText } from './types.ts'
import type { UiColumn, UiColumnPivoting, UiShowValuesAs, UiTable } from './types.ts'

/** A Values zone column: a `ColumnVO`, and its "show values as" mode (a Lattice key). */
export type ValueColumnVO = ColumnVO & { showAs?: UiShowValuesAs }

export type PivotState = Pick<
  IServerSideGetRowsRequest,
  'rowGroupCols' | 'pivotCols' | 'pivotMode'
> & { valueCols: ValueColumnVO[] }

export const EMPTY_PIVOT: PivotState = {
  rowGroupCols: [],
  valueCols: [],
  pivotCols: [],
  pivotMode: false,
}

/** The `ColumnVO` of a column. */
export const columnVO = (column: UiColumn): ColumnVO => ({
  id: column.id,
  displayName: headerText(column),
})

/** The state of a client table: its `grouping` and its `columnPivoting` state. */
export function pivotStateOf(table: UiTable): PivotState {
  const vo = (id: string): ColumnVO => {
    const column = table.getColumn?.(id)
    return column ? columnVO(column) : { id, displayName: id }
  }
  const pivoting = table.atoms.columnPivoting?.get()
  return {
    rowGroupCols: (table.atoms.grouping?.get() ?? []).map(vo),
    valueCols: (pivoting?.values ?? []).map(v => ({
      ...vo(v.column),
      aggFunc: v.fn,
      ...(v.showAs && { showAs: v.showAs }),
    })),
    pivotCols: (pivoting?.by ?? []).map(vo),
    pivotMode: pivoting?.enabled ?? false,
  }
}

/** The core `ColumnPivotingState` of a state. A value with no known `aggFunc` is a sum. */
export const toColumnPivoting = (state: PivotState): UiColumnPivoting => ({
  enabled: state.pivotMode,
  by: state.pivotCols.map(c => c.id),
  values: state.valueCols.map(c => ({
    column: c.id,
    fn: AGGREGATE_FNS.find(fn => fn === c.aggFunc) ?? 'sum',
    ...(c.showAs && { showAs: c.showAs }),
  })),
})

/** Writes a state to a client table: `grouping`, and `columnPivoting` when the table has it. */
export function applyPivotState(table: UiTable, state: PivotState): void {
  table.setGrouping?.(state.rowGroupCols.map(c => c.id))
  table.setColumnPivoting?.(toColumnPivoting(state))
}
