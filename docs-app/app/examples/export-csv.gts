import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { fromTable, toCsv } from '@ember-lattice/export'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders(4)
const orderId = (order: Order) => String(order.id)

export default class ExportCsv extends Component {
  @tracked csv = ''

  // The grid handle gives the table of the grid to an action.
  grid = LatticeGrid.stateHost()

  // `fromTable` reads the visible columns and the rows in display order, with the cell text
  // that the grid shows. In an app, give the text to `download(blob, 'orders.csv')`.
  export = () => {
    const table = this.grid.table
    if (table) this.csv = toCsv(fromTable(table), { eol: '\n' })
  }

  <template>
    <div class='demo'>
      <div class='demo-frame'>
        <LatticeGrid
          @data={{orders}}
          @getRowId={{orderId}}
          @stateHost={{this.grid}}
          @label='Orders'
          as |g|
        >
          <g.Column @id='id' @label='Order' @size={{80}} />
          <g.Column @id='customer' @label='Customer' @size={{180}} />
          <g.Column @id='total' @label='Total' @size={{110}} @format={{money}} @align='end' />
        </LatticeGrid>
      </div>
      <div class='demo-controls'>
        <Button data-test-export {{on 'click' this.export}}>Export CSV</Button>
      </div>
      <pre class='demo-output' tabindex='0' data-test-csv>{{this.csv}}</pre>
    </div>
  </template>
}
