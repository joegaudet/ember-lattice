// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/features/row-aggregation/rowAggregationFeature.ts @ 9.3.1.
import { assignPrototypeAPIs, assignTableAPIs } from '../../utils.ts'
import {
  aggregateColumnValue,
  cell_getIsAggregated,
  column_getAggregationFns,
  column_getAggregationValue,
  column_getAutoAggregationFn,
  formatAggregatedCellValue,
} from './rowAggregationFeature.utils.ts'
import type { TableFeature } from '../../types/TableFeatures.ts'

/**
 * Independent aggregation feature for grouped values and root/custom-row totals.
 */
export const rowAggregationFeature: TableFeature = {
  getDefaultColumnDef: () => ({
    aggregatedCell: ({ column, getValue }) =>
      formatAggregatedCellValue(
        getValue(),
        (column.columnDef as { aggregationFn?: unknown }).aggregationFn,
      ),
    aggregationFn: 'auto',
    maxAggregationDepth: 0,
  }),

  getDefaultTableOptions: () => ({
    manualAggregation: false,
  }),

  assignCellPrototype: (prototype, table) => {
    assignPrototypeAPIs('rowAggregationFeature', prototype, table, {
      cell_getIsAggregated: {
        fn: cell => cell_getIsAggregated(cell),
      },
    })
  },

  assignColumnPrototype: (prototype, table) => {
    assignPrototypeAPIs('rowAggregationFeature', prototype, table, {
      column_getAggregationFns: {
        fn: column => column_getAggregationFns(column),
      },
      column_getAggregationValue: {
        fn: (column, options) => column_getAggregationValue(column, options),
      },
      column_getAutoAggregationFn: {
        fn: column => column_getAutoAggregationFn(column),
        memoDeps: column => [
          column.table.getCoreRowModel(),
          column.table._rowModelFns.aggregationFns,
        ],
      },
    })
  },

  initColumnInstanceData: column => {
    // Per-column caches of this feature (see `rowAggregationFeature.utils.ts`).
    Object.assign(column, {
      _aggregationValueCache: undefined,
      _resolvedAggregationFnsCache: undefined,
    })
  },

  constructTableAPIs: table => {
    assignTableAPIs('rowAggregationFeature', table, {
      // Internal: the grouped row model aggregates through this, so tables
      // that group without this feature don't bundle the executor
      table__aggregateColumnValue: {
        fn: aggregateColumnValue,
      },
    })
  },
}
