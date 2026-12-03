import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { fromTable, toCsv } from '@ember-lattice/export'
import { makeOrders, money } from './data/orders.ts'

export default class ExportCsv extends Component {
  @tracked csv = ''

  table = constructTable({
    features: tableFeatures({
      coreReactivityFeature: emberReactivityBindings(),
      columnSizingFeature,
    }),
    data: makeOrders(4),
    getRowId: order => String(order.id),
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

  // `fromTable` reads the visible columns and the rows in display order, with the cell text
  // that the grid shows. In an app, give the text to `download(blob, 'orders.csv')`.
  export = () => (this.csv = toCsv(fromTable(this.table), { eol: '\n' }))

  <template>
    <div class='demo'>
      <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
      <div class='demo-controls'>
        <Button data-test-export {{on 'click' this.export}}>Export CSV</Button>
      </div>
      <pre class='demo-output' tabindex='0' data-test-csv>{{this.csv}}</pre>
    </div>
  </template>
}
