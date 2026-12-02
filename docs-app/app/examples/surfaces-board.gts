import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeBoard } from '@ember-lattice/ember'
import { makeOrders, STATUS_LABELS, STATUSES } from './data/orders.ts'
import type { Order, Status } from './data/orders.ts'

const idOf = (order: Order) => String(order.id)
const statusOf = (order: Order) => order.status
const statusLabel = (status: Status) => STATUS_LABELS[status]
const cardLabel = (order: Order) => `Order ${order.id}`

export default class SurfacesBoard extends Component {
  @tracked orders = makeOrders(12)

  /** The board does not change the items. The app changes the data on each move. */
  move = (order: Order, toLane: Status, toIndex: number) => {
    const rest = this.orders.filter(o => o.id !== order.id)
    const inLane = rest.filter(o => o.status === toLane)
    const before = inLane[toIndex]
    rest.splice(before ? rest.indexOf(before) : rest.length, 0, { ...order, status: toLane })
    this.orders = rest
  }

  <template>
    <div class='demo-frame demo-board'>
      <LatticeBoard
        @items={{this.orders}}
        @label='Orders by status'
        @getItemId={{idOf}}
        @lanes={{STATUSES}}
        @laneOf={{statusOf}}
        @laneLabel={{statusLabel}}
        @cardLabel={{cardLabel}}
        @onMove={{this.move}}
        @estimateSize={{56}}
        @headingLevel={{2}}
        as |order|
      >
        <div class='demo-card'>
          <strong>Order {{order.id}}</strong>
          <span>{{order.customer}}</span>
        </div>
      </LatticeBoard>
    </div>
  </template>
}
