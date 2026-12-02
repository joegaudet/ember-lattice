import Component from '@glimmer/component'
import {
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, statusText } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
})

const makeTable = () =>
  constructTable({
    features,
    data: makeOrders(),
    getRowId: order => String(order.id),
    // Pinned columns stay at the inline start or the inline end when the grid scrolls.
    initialState: { columnPinning: { start: ['id'], end: ['total'] } },
    columns: [
      {
        id: 'id',
        accessorKey: 'id',
        header: 'Order',
        size: 80,
        meta: { lattice: { align: 'end' } },
      },
      {
        // A column def with `columns` gives a group header row.
        id: 'who',
        header: 'Customer',
        columns: [
          { id: 'customer', accessorKey: 'customer', header: 'Name', size: 180 },
          { id: 'region', accessorKey: 'region', header: 'Region', size: 110 },
        ],
      },
      {
        id: 'state',
        header: 'Delivery',
        columns: [
          {
            id: 'status',
            accessorKey: 'status',
            header: 'Status',
            size: 110,
            meta: { lattice: { format: statusText } },
          },
          { id: 'date', accessorKey: 'date', header: 'Date', size: 130 },
          { id: 'items', accessorKey: 'items', header: 'Items', size: 90, minSize: 60 },
        ],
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

export default class GroupsPinning extends Component {
  table = makeTable()

  <template>
    <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
  </template>
}
