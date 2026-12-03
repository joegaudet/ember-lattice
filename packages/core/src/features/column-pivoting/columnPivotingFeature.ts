// Lattice: the pivot feature (ADR 0019). Not ported.
import { assignTableAPIs, cloneState, makeStateUpdater } from '../../utils.ts'
import { pivotRows } from './pivot.ts'
import type { ColumnPivotingState } from './columnPivotingFeature.types.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

/** Pivot mode off, no pivot columns and no values. */
export function getDefaultColumnPivotingState(): ColumnPivotingState {
  return { enabled: false, by: [], values: [] }
}

/**
 * Feature that adds pivot state (`columnPivoting`) and the client pivot (`getPivotResult`).
 * It is not in `stockFeatures`: add it to `features` to use it.
 */
export const columnPivotingFeature: TableFeature = {
  getInitialState: initialState => ({
    columnPivoting: getDefaultColumnPivotingState(),
    ...initialState,
  }),

  getDefaultTableOptions: table => ({
    onColumnPivotingChange: makeStateUpdater('columnPivoting', table),
  }),

  constructTableAPIs: table => {
    assignTableAPIs('columnPivotingFeature', table, {
      table_setColumnPivoting: {
        fn: updater => table.options.onColumnPivotingChange?.(updater),
      },
      table_resetColumnPivoting: {
        fn: (defaultState?: boolean) =>
          table.options.onColumnPivotingChange?.(
            defaultState
              ? getDefaultColumnPivotingState()
              : cloneState(table.initialState.columnPivoting ?? getDefaultColumnPivotingState()),
          ),
      },
      table_getPivotResult: {
        fn: () => {
          const state = table.atoms.columnPivoting?.get()
          if (!state?.enabled) return undefined
          const model = table.getFilteredRowModel?.() ?? table.getCoreRowModel()
          return pivotRows(model.flatRows, table.atoms.grouping?.get() ?? [], state)
        },
        memoDeps: () => [
          table.atoms.columnPivoting?.get(),
          table.atoms.grouping?.get(),
          table.getFilteredRowModel?.() ?? table.getCoreRowModel(),
        ],
      },
    })
  },
}
