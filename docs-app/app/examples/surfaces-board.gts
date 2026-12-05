import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { Badge } from '@ember-joinery/ember'
import { LatticeBoard } from '@ember-lattice/ember'
import { makeOrders } from './data/orders.ts'
import type { Order, Status } from './data/orders.ts'

const statusOf = (order: Order) => order.status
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
      {{! Each b.Lane declares one lane, in order. b.Card gives the content of each card. }}
      <LatticeBoard
        @items={{this.orders}}
        @label='Orders by status'
        @laneOf={{statusOf}}
        @cardLabel={{cardLabel}}
        @onMove={{this.move}}
        @estimateSize={{56}}
        @headingLevel={{2}}
        as |b|
      >
        <b.Lane @key='new' @label='New' />
        <b.Lane @key='packed' @label='Packed' />
        <b.Lane @key='shipped' @label='Shipped'>
          <:header as |lane|>
            {{lane.label}}
            <Badge @variant='secondary'>{{lane.count}} orders</Badge>
          </:header>
        </b.Lane>
        <b.Card as |order|>
          <div class='demo-card'>
            <strong>Order {{order.id}}</strong>
            <span>{{order.customer}}</span>
          </div>
        </b.Card>
      </LatticeBoard>
    </div>
  </template>
}
