import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  rowSelectionFeature,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  rowSelectionFeature,
})

export default class RowSelection extends Component {
  table = constructTable({
    features,
    data: makeOrders(),
    getRowId: order => String(order.id),
    columns: [
      selectionColumn(),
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

  /** The selection is table state: `rowSelection`, a map of row IDs. */
  get selected() {
    return Object.keys(this.table.atoms.rowSelection.get()).length
  }

  clear = () => this.table.resetRowSelection()

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <span role='status' data-test-selected>{{this.selected}} selected</span>
        <Button
          @variant='outline'
          @size='sm'
          data-test-clear
          {{on 'click' this.clear}}
        >Clear</Button>
      </div>
      <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
    </div>
  </template>
}
