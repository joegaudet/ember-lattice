import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { ColumnSparkline, LineSparkline } from '@ember-lattice/charts'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders } from './data/orders.ts'

const table = constructTable({
  features: tableFeatures({
    coreReactivityFeature: emberReactivityBindings(),
    columnSizingFeature,
  }),
  data: makeOrders(),
  getRowId: order => String(order.id),
  columns: [
    { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
    // A sparkline keeps no state, so a cheap cell is correct.
    {
      id: 'trend',
      accessorKey: 'trend',
      header: 'Trend',
      size: 140,
      meta: { lattice: { cell: LineSparkline, cellKind: 'cheap' } },
    },
    {
      id: 'days',
      accessorKey: 'trend',
      header: 'Days',
      size: 140,
      meta: { lattice: { cell: ColumnSparkline, cellKind: 'cheap' } },
    },
  ],
})

<template>
  <div class='demo-frame'><LatticeGrid @table={{table}} @label='Sales trends' /></div>
</template>
