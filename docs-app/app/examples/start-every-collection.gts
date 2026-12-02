import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { ToggleGroup } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeBoard, LatticeGrid, LatticeList } from '@ember-lattice/ember'
import { makeOrders, money, STATUS_LABELS, STATUSES } from './data/orders.ts'
import type { Order, Status } from './data/orders.ts'

type View = 'table' | 'list' | 'board'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
})

const idOf = (order: Order) => String(order.id)
const statusOf = (order: Order) => order.status
const statusLabel = (status: Status) => STATUS_LABELS[status]
const isView = (view: View, value: View) => view === value

/** One data set. The table, the list and the board all show `this.orders`. */
export default class EveryCollection extends Component {
  @tracked view: View = 'table'
  @tracked orders = makeOrders(24)

  table = constructTable({
    features,
    data: this.orders,
    getRowId: idOf,
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
      {
        id: 'status',
        accessorKey: 'status',
        header: 'Status',
        size: 110,
        meta: { lattice: { format: (value: unknown) => STATUS_LABELS[value as Status] } },
      },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 100,
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })

  pick = (value: string) => {
    if (value) this.view = value as View
  }

  /** A board move is an edit: the app changes the data, and every view follows. */
  move = (order: Order, toLane: Status) => {
    this.orders = this.orders.map(o => (o.id === order.id ? { ...o, status: toLane } : o))
    this.table.setOptions(old => ({ ...old, data: this.orders }))
  }

  <template>
    <div class='demo'>
      <ToggleGroup
        @type='single'
        @variant='outline'
        @value={{this.view}}
        @onValueChange={{this.pick}}
        aria-label='View'
        as |g|
      >
        <g.Item @value='table'>Table</g.Item>
        <g.Item @value='list'>List</g.Item>
        <g.Item @value='board'>Board</g.Item>
      </ToggleGroup>

      <div class='demo-frame demo-frame-tall demo-board'>
        {{#if (isView this.view 'table')}}
          <LatticeGrid @table={{this.table}} @label='Orders' />
        {{else if (isView this.view 'list')}}
          <LatticeList
            @items={{this.orders}}
            @label='Orders'
            @getItemId={{idOf}}
            @estimateSize={{64}}
            as |order|
          >
            <div class='demo-card'>
              <a href='#order-{{order.id}}'><strong>Order
                  {{order.id}}:
                  {{order.customer}}</strong></a>
              <span>{{statusLabel order.status}} · {{money order.total}}</span>
            </div>
          </LatticeList>
        {{else}}
          <LatticeBoard
            @items={{this.orders}}
            @label='Orders by status'
            @getItemId={{idOf}}
            @lanes={{STATUSES}}
            @laneOf={{statusOf}}
            @laneLabel={{statusLabel}}
            @onMove={{this.move}}
            @estimateSize={{56}}
            as |order|
          >
            <div class='demo-card'>
              <strong>Order {{order.id}}</strong>
              <span>{{order.customer}}</span>
            </div>
          </LatticeBoard>
        {{/if}}
      </div>
    </div>
  </template>
}
