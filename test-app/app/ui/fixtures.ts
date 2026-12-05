// A table for the `@ember-lattice/ui` tests: typed values (text, number, ISO date, blanks) and
// one column with more than 200 distinct values. It has every feature that the UI writes.
import {
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnPivotingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  createFacetedMinMaxValues,
  createFacetedRowModel,
  createFacetedUniqueValues,
  createFilteredRowModel,
  createGroupedRowModel,
  createSortedRowModel,
  emberReactivityBindings,
  globalFilteringFeature,
  rowAggregationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { AnyValue, ColumnDef, TableState } from '@ember-lattice/core'
import { GridColumnMenu, globalFilterFn, latticeFilterFns } from '@ember-lattice/ui'

export const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  globalFilteringFeature,
  rowAggregationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  filteredRowModel: createFilteredRowModel(),
  facetedRowModel: createFacetedRowModel(),
  facetedUniqueValues: createFacetedUniqueValues(),
  facetedMinMaxValues: createFacetedMinMaxValues(),
  groupedRowModel: createGroupedRowModel(),
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
  filterFns: latticeFilterFns,
})

export interface Order {
  id: number
  customer: string
  city: string | null
  amount: number | null
  placed: string
  sku: string
}

const CITIES = ['Oslo', 'Paris', 'Lima', null]
const NAMES = ['Ada', 'Ben', 'Cy', 'Dee', 'Eve']

/** Row `i`: the values come from the index, so each test knows them. */
export function order(i: number): Order {
  return {
    id: i,
    customer: NAMES[i % NAMES.length]!,
    city: CITIES[i % CITIES.length]!,
    amount: i % 7 === 6 ? null : i * 10,
    placed: `2024-01-${String((i % 28) + 1).padStart(2, '0')}`,
    sku: `SKU-${String(i).padStart(4, '0')}`,
  }
}

// The template form (ADR 0028) -----------------------------------------------------------------

/** The rows of an order grid, for `@data`. */
export const orderRows = (rowCount: number): Order[] =>
  Array.from({ length: rowCount }, (_, i) => order(i))

/** The ID of an order, for `@getRowId`. */
export const orderId = (row: Order) => `o${row.id}`

/** The table options of an order grid, for `@tableOptions`: the global filter of the UI. */
export const orderOptions = { globalFilterFn }

// The engine form --------------------------------------------------------------------------------

export type OrderColumnDef = ColumnDef<typeof features, Order>

export const orderColumns = (): Array<OrderColumnDef> => [
  {
    id: 'who',
    header: 'Who',
    columns: [
      {
        id: 'customer',
        header: 'Customer',
        accessorKey: 'customer',
        filterFn: 'node',
        meta: { latticeUi: { filter: 'text' } },
      },
      {
        id: 'city',
        header: 'City',
        accessorKey: 'city',
        filterFn: 'node',
        meta: { latticeUi: { filter: 'set' } },
      },
    ],
  },
  {
    id: 'amount',
    header: 'Amount',
    accessorKey: 'amount',
    filterFn: 'node',
    sortFn: 'basic',
    meta: { latticeUi: { filter: 'number' } },
  },
  {
    id: 'placed',
    header: 'Placed',
    accessorKey: 'placed',
    filterFn: 'node',
    meta: { latticeUi: { filter: 'date' } },
  },
  {
    id: 'sku',
    header: 'SKU',
    accessorKey: 'sku',
    filterFn: 'node',
    meta: { latticeUi: { filter: 'set' } },
  },
]

/** Puts the column menu in the header slot of each leaf column. */
// The `columns` of a group def are `ColumnDef<…, AnyValue>`, so the walk uses that type.
const withHeaderMenus = (
  columns: ReadonlyArray<ColumnDef<typeof features, Order, AnyValue>>,
): Array<ColumnDef<typeof features, Order, AnyValue>> =>
  columns.map(def =>
    'columns' in def && def.columns
      ? { ...def, columns: withHeaderMenus(def.columns) }
      : { ...def, meta: { ...def.meta, lattice: { header: GridColumnMenu } } },
  )

export function makeOrders(
  rowCount: number,
  initialState?: Partial<TableState<typeof features>>,
  options: { headerMenus?: boolean } = {},
) {
  return constructTable({
    features,
    columns: options.headerMenus ? withHeaderMenus(orderColumns()) : orderColumns(),
    data: Array.from({ length: rowCount }, (_, i) => order(i)),
    getRowId: (row: Order) => `o${row.id}`,
    globalFilterFn,
    initialState: initialState ?? {},
  })
}

export type OrderTable = ReturnType<typeof makeOrders>

export const pivotFeatures = tableFeatures({ ...features, columnPivotingFeature })

/** The orders with the client pivot feature (`columnPivoting` state). */
export function makePivotOrders(rowCount: number) {
  return constructTable({
    features: pivotFeatures,
    columns: orderColumns() as Array<ColumnDef<typeof pivotFeatures, Order>>,
    data: Array.from({ length: rowCount }, (_, i) => order(i)),
    getRowId: (row: Order) => `o${row.id}`,
  })
}
