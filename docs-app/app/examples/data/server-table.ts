// A table in manual mode, for the row model examples: the row model sorts and filters, not the
// table. The columns are the order columns.
import {
  cellSelectionFeature,
  columnFilteringFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  rowSortingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import { money, statusText } from './orders.ts'
import type { Order } from './orders.ts'

export const serverFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnFilteringFeature,
  columnSizingFeature,
  rowSortingFeature,
})

export function makeServerTable() {
  return constructTable({
    features: serverFeatures,
    data: [] as Order[],
    manualSorting: true,
    manualFiltering: true,
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 90 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
      {
        id: 'status',
        accessorKey: 'status',
        header: 'Status',
        size: 110,
        meta: { lattice: { format: statusText } },
      },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 110,
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })
}

/** The server features and cell ranges (`cellSelectionFeature`). */
export const serverRangeFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  cellSelectionFeature,
  columnFilteringFeature,
  columnSizingFeature,
  rowSortingFeature,
})

/** `makeServerTable` with cell ranges, for a copy of a range over rows that are not loaded. */
export function makeServerRangeTable() {
  return constructTable({
    features: serverRangeFeatures,
    data: [] as Order[],
    manualSorting: true,
    manualFiltering: true,
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 90 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
      {
        id: 'status',
        accessorKey: 'status',
        header: 'Status',
        size: 110,
        meta: { lattice: { format: statusText } },
      },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 110,
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })
}
