// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/features/global-filtering/globalFilteringFeature.ts @ 9.3.1.
import { assignPrototypeAPIs, assignTableAPIs, makeStateUpdater } from '../../utils.ts'
import {
  column_getCanGlobalFilter,
  table_getGlobalAutoFilterFn,
  table_getGlobalFilterFn,
  table_resetGlobalFilter,
  table_setGlobalFilter,
} from './globalFilteringFeature.utils.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

/**
 * Feature that adds global filtering state, defaults, and global filter APIs.
 */
export const globalFilteringFeature: TableFeature = {
  getInitialState: initialState => {
    return {
      globalFilter: undefined,
      ...initialState,
    }
  },

  getDefaultTableOptions: table => {
    return {
      onGlobalFilterChange: makeStateUpdater('globalFilter', table),
      globalFilterFn: 'auto',
      getColumnCanGlobalFilter: column => {
        if (
          'enableGlobalFilter' in column.columnDef &&
          column.columnDef.enableGlobalFilter === true
        ) {
          return true
        }

        const row = table
          .getCoreRowModel()
          .flatRows.find(row => row.getAllCellsByColumnId()[column.id]?.getValue() != null)
        const value = row?.getAllCellsByColumnId()[column.id]?.getValue()

        return typeof value === 'string' || typeof value === 'number'
      },
    }
  },

  assignColumnPrototype: (prototype, table) => {
    assignPrototypeAPIs('globalFilteringFeature', prototype, table, {
      column_getCanGlobalFilter: {
        fn: column => column_getCanGlobalFilter(column),
      },
    })
  },

  constructTableAPIs: table => {
    assignTableAPIs('globalFilteringFeature', table, {
      table_getGlobalAutoFilterFn: {
        fn: () => table_getGlobalAutoFilterFn(),
      },
      table_getGlobalFilterFn: {
        fn: () => table_getGlobalFilterFn(table),
      },
      table_setGlobalFilter: {
        fn: updater => table_setGlobalFilter(table, updater),
      },
      table_resetGlobalFilter: {
        fn: defaultState => table_resetGlobalFilter(table, defaultState),
      },
    })
  },
}
