import Component from '@glimmer/component'
import {
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import { makeOrders, money, statusText } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

// 1,000 orders: the grid renders only the rows in view.
const makeTable = () =>
  constructTable({
    features,
    data: makeOrders(1000),
    getRowId: order => String(order.id),
    initialState: { columnPinning: { start: ['__lattice_select', 'id'], end: [] } },
    columns: [
      selectionColumn(),
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80, sortFn: 'basic' },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180, sortFn: 'basic' },
      { id: 'region', accessorKey: 'region', header: 'Region', size: 100, sortFn: 'basic' },
      {
        id: 'status',
        accessorKey: 'status',
        header: 'Status',
        size: 100,
        sortFn: 'basic',
        meta: { lattice: { format: statusText } },
      },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 100,
        sortFn: 'basic',
        meta: { lattice: { format: money, align: 'end' } },
      },
      { id: 'date', accessorKey: 'date', header: 'Date', size: 120, sortFn: 'basic' },
    ],
  })

export default class SurfacesGrid extends Component {
  table = makeTable()

  <template>
    <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
  </template>
}
