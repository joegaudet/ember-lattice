import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { fn } from '@ember/helper'
import { Button } from '@ember-joinery/ember'
import {
  columnOrderingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnOrderingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
})

const IDS = ['id', 'customer', 'region', 'items', 'total']

export default class VisibilityOrder extends Component {
  table = constructTable({
    features,
    data: makeOrders(),
    getRowId: order => String(order.id),
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
      { id: 'region', accessorKey: 'region', header: 'Region', size: 110 },
      { id: 'items', accessorKey: 'items', header: 'Items', size: 90 },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 110,
        meta: { lattice: { format: money } },
      },
    ],
  })

  get columns() {
    return this.table.getAllLeafColumns()
  }

  labelOf = (id: string) => String(this.table.getColumn(id)?.columnDef.header ?? id)

  isVisible = (id: string) => this.table.getColumn(id)?.getIsVisible() ?? false

  toggle = (id: string, event: Event) => {
    this.table.getColumn(id)?.toggleVisibility((event.target as HTMLInputElement).checked)
  }

  /** The column order is table state: a list of column IDs. */
  totalFirst = () => this.table.setColumnOrder(['total', ...IDS.filter(id => id !== 'total')])
  reset = () => this.table.setColumnOrder(IDS)

  <template>
    <div class='demo'>
      <fieldset class='demo-controls'>
        <legend>Columns</legend>
        {{#each this.columns as |column|}}
          <label>
            <input
              type='checkbox'
              checked={{this.isVisible column.id}}
              data-column={{column.id}}
              {{on 'change' (fn this.toggle column.id)}}
            />
            {{this.labelOf column.id}}
          </label>
        {{/each}}
      </fieldset>
      <div class='demo-controls'>
        <Button @variant='outline' data-test-total-first {{on 'click' this.totalFirst}}>Total first</Button>
        <Button @variant='outline' data-test-reset {{on 'click' this.reset}}>Reset order</Button>
      </div>
      <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
    </div>
  </template>
}
