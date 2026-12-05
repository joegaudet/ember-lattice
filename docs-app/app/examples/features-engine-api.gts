import Component from '@glimmer/component'
import {
  columnSizingFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFns,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid, LatticeList } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

// The engine form: the app makes the table. The table has only the features that it gets.
const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns,
})

export default class EngineApi extends Component {
  table = constructTable({
    features,
    data: makeOrders(12),
    getRowId: order => String(order.id),
    initialState: { sorting: [{ id: 'total', desc: true }] },
    // A column def has the column options of the grid in `meta.lattice`.
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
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
      <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
      {{! The list shows the rows of the same table. A sort in the grid also sorts the list. }}
      <div class='demo-frame'>
        <LatticeList
          @table={{this.table}}
          @label='Orders by the sort of the grid'
          @estimateSize={{40}}
          as |row|
        >
          <div class='demo-row'>
            {{! In a list, each item holds its own focusable content. }}
            <a href='#order-{{row.original.id}}'>{{row.original.customer}}</a>
            <span>{{money row.original.total}}</span>
          </div>
        </LatticeList>
      </div>
    </div>
  </template>
}
