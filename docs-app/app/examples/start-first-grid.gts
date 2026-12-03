import { constructTable, emberReactivityBindings, tableFeatures } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders } from './data/orders.ts'

const table = constructTable({
  features: tableFeatures({ coreReactivityFeature: emberReactivityBindings() }),
  data: makeOrders(),
  columns: [
    { id: 'id', accessorKey: 'id', header: 'Order' },
    { id: 'customer', accessorKey: 'customer', header: 'Customer' },
    { id: 'total', accessorKey: 'total', header: 'Total' },
  ],
})

<template>
  <div class='demo-frame'><LatticeGrid @table={{table}} @label='Orders' /></div>
</template>
