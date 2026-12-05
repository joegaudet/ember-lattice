import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { LatticeGrid } from '@ember-lattice/ember'
import { FindBar, FindModel, GridColumnMenu, SideBar } from '@ember-lattice/ui'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'
import { uiFeatures, uiOptions } from './data/ui-features.ts'

const orders = makeOrders(200)
const orderId = (order: Order) => String(order.id)

export default class SideBarFind extends Component {
  // The grid handle: the find bar uses it to scroll the grid to the current match.
  grid = LatticeGrid.stateHost()
  /** The find model reads the table of the grid. The handle gives it after the first render. */
  @tracked find: FindModel | undefined

  constructor(owner: unknown, args: object) {
    super(owner as never, args as never)
    registerDestructor(
      this,
      this.grid.onTable(table => (this.find = new FindModel(table))),
    )
  }

  <template>
    <div class='demo'>
      {{#if this.find}}
        <FindBar @model={{this.find}} @grid={{this.grid}} />
      {{/if}}
      <div class='demo-frame demo-frame-tall'>
        <LatticeGrid
          @data={{orders}}
          @getRowId={{orderId}}
          @features={{uiFeatures}}
          @tableOptions={{uiOptions}}
          @label='Orders'
          @find={{this.find}}
          @stateHost={{this.grid}}
        >
          <:columns as |g|>
            <g.Column @id='id' @label='Order' @size={{90}} @sortable={{true}} />
            <g.Column
              @id='customer'
              @label='Customer'
              @size={{190}}
              @sortable={{true}}
              @filterFn='node'
              @filter='text'
              @headerEnd={{GridColumnMenu}}
            />
            <g.Column
              @id='region'
              @label='Region'
              @size={{130}}
              @sortable={{true}}
              @filterFn='node'
              @filter='set'
              @headerEnd={{GridColumnMenu}}
            />
            <g.Column
              @id='total'
              @label='Total'
              @size={{130}}
              @sortable={{true}}
              @filterFn='node'
              @filter='number'
              @headerEnd={{GridColumnMenu}}
              @format={{money}}
              @align='end'
            />
            <g.Column
              @id='date'
              @label='Date'
              @size={{140}}
              @sortable={{true}}
              @filterFn='node'
              @filter='date'
            />
          </:columns>
          <:sideBar as |grid|><SideBar @table={{grid.table}} /></:sideBar>
        </LatticeGrid>
      </div>
    </div>
  </template>
}
