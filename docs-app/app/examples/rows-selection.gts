import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridState } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

export default class RowSelection extends Component {
  /** The selection is table state: `rowSelection`, a map of row IDs. The app keeps it. */
  @tracked rowSelection: Record<string, boolean> = {}

  get state(): GridState {
    return { rowSelection: this.rowSelection }
  }

  onStateChange = (state: GridState) => {
    this.rowSelection = state['rowSelection'] as Record<string, boolean>
  }

  get selected() {
    return Object.keys(this.rowSelection).length
  }

  clear = () => (this.rowSelection = {})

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
      <div class='demo-frame'>
        <LatticeGrid
          @data={{orders}}
          @getRowId={{orderId}}
          @state={{this.state}}
          @onStateChange={{this.onStateChange}}
          @label='Orders'
          as |g|
        >
          <g.SelectionColumn />
          <g.Column @id='id' @label='Order' @size={{80}} />
          <g.Column @id='customer' @label='Customer' @size={{180}} />
          <g.Column @id='total' @label='Total' @size={{110}} @format={{money}} @align='end' />
        </LatticeGrid>
      </div>
    </div>
  </template>
}
