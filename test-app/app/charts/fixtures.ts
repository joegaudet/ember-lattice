// A small sales table for the chart tests: a month, two number columns and a trend array.
import {
  aggregationFns,
  columnGroupingFeature,
  constructTable,
  createExpandedRowModel,
  createGroupedRowModel,
  createSortedRowModel,
  emberReactivityBindings,
  rowAggregationFeature,
  rowExpandingFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import type { LatticeColumnMeta } from '@ember-lattice/ember'

export const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  rowSelectionFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

export interface Sales {
  month: string
  sales: number
  cost: number
  trend: number[]
}

export const SALES: Sales[] = [
  { month: 'Jan', sales: 186, cost: 80, trend: [1, 5, 3, 9, 5] },
  { month: 'Feb', sales: 305, cost: 200, trend: [-2, 4, 0] },
  { month: 'Mar', sales: 237, cost: 120, trend: [] },
  { month: 'Apr', sales: 73, cost: 190, trend: [7] },
]

/** The row ID of a month of `SALES`: `jan`, `feb`, `mar` or `apr`. */
export const salesId = (row: Sales) => row.month.toLowerCase()

/** The engine form of the sales table, for the chart stories. */
export function makeSalesTable(trendCell?: LatticeColumnMeta['cell']) {
  const columns: Array<ColumnDef<typeof features, Sales>> = [
    { id: 'month', header: 'Month', accessorFn: row => row.month, sortFn: 'basic' },
    { id: 'sales', header: 'Sales', accessorFn: row => row.sales, sortFn: 'basic' },
    { id: 'cost', header: 'Cost', accessorFn: row => row.cost, sortFn: 'basic' },
    {
      id: 'trend',
      header: 'Trend',
      accessorFn: row => row.trend,
      meta: trendCell ? { lattice: { cell: trendCell, cellKind: 'cheap' } } : undefined,
    },
  ]
  return constructTable({
    features,
    columns,
    data: SALES,
    getRowId: salesId,
  })
}

export type SalesTable = ReturnType<typeof makeSalesTable>

export const groupedFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnGroupingFeature,
  rowAggregationFeature,
  rowExpandingFeature,
  groupedRowModel: createGroupedRowModel(),
  expandedRowModel: createExpandedRowModel(),
  aggregationFns,
})

export interface RegionSales {
  region: string
  month: string
  sales: number
}

/** The sales of two regions. Group them with `@features={{groupedFeatures}}`. */
export const REGION_SALES: RegionSales[] = [
  { region: 'East', month: 'Jan', sales: 10 },
  { region: 'East', month: 'Feb', sales: 20 },
  { region: 'West', month: 'Jan', sales: 5 },
]

/** The text of an amount of `REGION_SALES`: `$30`. */
export const dollars = (value: unknown) => `$${String(value)}`
