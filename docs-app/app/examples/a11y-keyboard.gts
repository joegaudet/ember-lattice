import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  rowSelectionFeature,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

const table = constructTable({
  features: tableFeatures({
    coreReactivityFeature: emberReactivityBindings(),
    columnSizingFeature,
    rowSelectionFeature,
  }),
  data: makeOrders(),
  getRowId: order => String(order.id),
  columns: [
    { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
    { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
    { id: 'region', accessorKey: 'region', header: 'Region', size: 110 },
    {
      id: 'total',
      accessorKey: 'total',
      header: 'Total',
      size: 110,
      meta: { lattice: { format: money, align: 'end' } },
    },
  ],
})

<template>
  <div class='demo'>
    <p>Click a cell, or Tab to the grid. Then use the arrow keys, Home, End, PageUp and PageDown.</p>
    <div class='demo-frame'><LatticeGrid @table={{table}} @label='Orders' /></div>
  </div>
</template>
