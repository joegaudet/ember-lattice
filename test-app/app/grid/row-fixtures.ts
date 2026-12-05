// Tables for the row feature tests of `LatticeGrid` (ADR 0018): client groups with aggregates,
// tree data, pinned rows and row spans. The perf test uses `fixtures.ts`, not these features.
import {
  aggregationFns,
  cellSpanningFeature,
  columnGroupingFeature,
  columnPinningFeature,
  columnSizingFeature,
  constructTable,
  createExpandedRowModel,
  createGroupedRowModel,
  emberReactivityBindings,
  rowAggregationFeature,
  rowExpandingFeature,
  rowPinningFeature,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef, TableState } from '@ember-lattice/core'

export const rowFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  cellSpanningFeature,
  columnGroupingFeature,
  columnPinningFeature,
  columnSizingFeature,
  rowAggregationFeature,
  rowExpandingFeature,
  rowPinningFeature,
  groupedRowModel: createGroupedRowModel(),
  expandedRowModel: createExpandedRowModel(),
  aggregationFns,
})

export interface Sale {
  id: string
  region: string
  city: string
  amount: number
  children?: Sale[]
}

/** Six sales in two regions. The East total is 60, the West total is 150. */
export const SALES: Sale[] = [
  { id: 's1', region: 'East', city: 'Boston', amount: 10 },
  { id: 's2', region: 'East', city: 'Boston', amount: 20 },
  { id: 's3', region: 'East', city: 'Albany', amount: 30 },
  { id: 's4', region: 'West', city: 'Fresno', amount: 40 },
  { id: 's5', region: 'West', city: 'Fresno', amount: 50 },
  { id: 's6', region: 'West', city: 'Eugene', amount: 60 },
]

/** The ID of a sale, for `@getRowId`. */
export const saleId = (sale: Sale) => sale.id

/** The table option of tree data, for `@tableOptions`: the child rows of a sale. */
export const treeOptions = { getSubRows: (sale: Sale) => sale.children }

export const saleColumns: Array<ColumnDef<typeof rowFeatures, Sale>> = [
  { id: 'region', accessorKey: 'region', header: 'Region', size: 120 },
  { id: 'city', accessorKey: 'city', header: 'City', size: 120 },
  { id: 'amount', accessorKey: 'amount', header: 'Amount', size: 100, aggregationFn: 'sum' },
]

export function makeSalesTable(
  options: {
    data?: Sale[]
    columns?: Array<ColumnDef<typeof rowFeatures, Sale>>
    initialState?: Partial<TableState<typeof rowFeatures>>
  } = {},
) {
  return constructTable({
    features: rowFeatures,
    columns: options.columns ?? saleColumns,
    data: options.data ?? SALES,
    getRowId: (row: Sale) => row.id,
    getSubRows: (row: Sale) => row.children,
    initialState: options.initialState ?? {},
  })
}

/** A tree of folders: two roots, one with two children, and one grandchild. */
export const TREE: Sale[] = [
  {
    id: 't1',
    region: 'Root A',
    city: '',
    amount: 1,
    children: [
      {
        id: 't1a',
        region: 'Child A1',
        city: '',
        amount: 2,
        children: [{ id: 't1a1', region: 'Leaf', city: '', amount: 3 }],
      },
      { id: 't1b', region: 'Child A2', city: '', amount: 4 },
    ],
  },
  { id: 't2', region: 'Root B', city: '', amount: 5 },
]

/** Many sales in a few regions, for scroll tests. */
export function manySales(regions: number, perRegion: number): Sale[] {
  const out: Sale[] = []
  for (let r = 0; r < regions; r++) {
    for (let i = 0; i < perRegion; i++) {
      out.push({ id: `s${r}-${i}`, region: `Region ${r}`, city: `City ${i}`, amount: i })
    }
  }
  return out
}
