import Component from '@glimmer/component'
import {
  columnGroupingFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  rowExpandingFeature,
  rowSortingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import { arrayDataSource, ServerRowModel } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, ORDER_ALLOW_LIST } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnGroupingFeature,
  columnSizingFeature,
  rowExpandingFeature,
  rowSortingFeature,
})

// Manual mode: the row model groups and aggregates, not the table.
const makeTable = () =>
  constructTable({
    features,
    data: [] as Order[],
    manualGrouping: true,
    manualSorting: true,
    initialState: { grouping: ['region'] },
    columns: [
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 200 },
      { id: 'region', accessorKey: 'region', header: 'Region', size: 110 },
      { id: 'items', accessorKey: 'items', header: 'Items', size: 90 },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 120,
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })

export default class RowsGrouping extends Component {
  table = makeTable()
  // The rows in memory, behind the same interface as a server. Each group row loads its rows
  // when it opens, and shows the sums of its rows.
  rows = new ServerRowModel({
    source: arrayDataSource(makeOrders(), ORDER_ALLOW_LIST),
    table: this.table,
    blockSize: 50,
    aggregate: [
      { column: 'total', fn: 'sum' },
      { column: 'items', fn: 'sum' },
    ],
  })

  <template>
    <div class='demo-frame'><LatticeGrid
        @table={{this.table}}
        @rowModel={{this.rows}}
        @label='Orders by region'
      /></div>
  </template>
}
