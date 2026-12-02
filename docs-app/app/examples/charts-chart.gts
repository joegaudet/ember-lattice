import {
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeChart } from '@ember-lattice/charts'
import { makeOrders } from './data/orders.ts'

const table = constructTable({
  features: tableFeatures({
    coreReactivityFeature: emberReactivityBindings(),
    rowSortingFeature,
    sortedRowModel: createSortedRowModel(),
    sortFns: { basic: sortFn_basic },
  }),
  data: makeOrders(6),
  getRowId: order => String(order.id),
  columns: [
    { id: 'customer', accessorKey: 'customer', header: 'Customer' },
    { id: 'total', accessorKey: 'total', header: 'Total', sortFn: 'basic' },
    { id: 'items', accessorKey: 'items', header: 'Items', sortFn: 'basic' },
  ],
})

// The chart follows the current rows of the table: its sort, its filter and its groups.
const COLUMNS = ['total']

<template>
  <div class='demo'>
    <LatticeChart @table={{table}} @columns={{COLUMNS}} @type='bar' @label='Total by order' />
  </div>
</template>
