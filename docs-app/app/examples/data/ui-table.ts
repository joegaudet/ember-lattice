// A table of orders with every feature that the grid UI writes: filters, facets, the quick
// filter, pinning, visibility, order, grouping and selection.
import {
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  createFacetedRowModel,
  createFacetedUniqueValues,
  createFilteredRowModel,
  createSortedRowModel,
  emberReactivityBindings,
  globalFilteringFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { GridColumnMenu, globalFilterFn, latticeFilterFns } from '@ember-lattice/ui'
import { makeOrders, money } from './orders.ts'
import type { Order } from './orders.ts'

export const uiFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  columnOrderingFeature,
  columnPinningFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  globalFilteringFeature,
  rowSelectionFeature,
  rowSortingFeature,
  filteredRowModel: createFilteredRowModel(),
  facetedRowModel: createFacetedRowModel(),
  facetedUniqueValues: createFacetedUniqueValues(),
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
  // Every filter UI writes a protocol filter node. The `node` filter function applies them all.
  filterFns: latticeFilterFns,
})

const columns: Array<ColumnDef<typeof uiFeatures, Order>> = [
  { id: 'id', accessorKey: 'id', header: 'Order', size: 90, sortFn: 'basic' },
  {
    id: 'customer',
    accessorKey: 'customer',
    header: 'Customer',
    size: 190,
    filterFn: 'node',
    // The column menu goes in the header slot of the column.
    meta: { latticeUi: { filter: 'text' }, lattice: { header: GridColumnMenu } },
  },
  {
    id: 'region',
    accessorKey: 'region',
    header: 'Region',
    size: 130,
    filterFn: 'node',
    meta: { latticeUi: { filter: 'set' }, lattice: { header: GridColumnMenu } },
  },
  {
    id: 'total',
    accessorKey: 'total',
    header: 'Total',
    size: 130,
    sortFn: 'basic',
    filterFn: 'node',
    meta: {
      latticeUi: { filter: 'number' },
      lattice: { header: GridColumnMenu, format: money, align: 'end' },
    },
  },
  {
    id: 'date',
    accessorKey: 'date',
    header: 'Date',
    size: 140,
    filterFn: 'node',
    meta: { latticeUi: { filter: 'date' } },
  },
]

export function makeUiTable(count = 48) {
  return constructTable({
    features: uiFeatures,
    data: makeOrders(count),
    getRowId: (order: Order) => String(order.id),
    globalFilterFn,
    columns,
  })
}
