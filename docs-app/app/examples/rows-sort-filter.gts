import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Input, Label } from '@ember-joinery/ember'
import {
  columnFilteringFeature,
  createFilteredRowModel,
  filterFn_includesString,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridState, GridTable } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

// The grid sorts by default. A filter needs the filtering feature and its row model.
const features = {
  columnFilteringFeature,
  filteredRowModel: createFilteredRowModel(),
  filterFns: { includesString: filterFn_includesString },
}

// Sort by region, then by total. Shift+click on a header adds a column to the sort.
const initialState = { sorting: [{ id: 'region', desc: false }] }

/** The number of rows after the filter. */
const shownOf = (table: GridTable) => table.getRowModel().rows.length

export default class SortFilter extends Component {
  @tracked customer = ''

  /** The filter is table state. The app keeps the text and gives it to the grid. */
  get state(): GridState {
    return { columnFilters: this.customer ? [{ id: 'customer', value: this.customer }] : [] }
  }

  filter = (event: Event) => (this.customer = (event.target as HTMLInputElement).value)

  <template>
    <div class='demo-frame'>
      <LatticeGrid
        @data={{orders}}
        @getRowId={{orderId}}
        @features={{features}}
        @initialState={{initialState}}
        @state={{this.state}}
        @label='Orders'
      >
        <:columns as |g|>
          <g.Column @id='id' @label='Order' @size={{80}} @sortable={{true}} />
          <g.Column
            @id='customer'
            @label='Customer'
            @size={{180}}
            @sortable={{true}}
            @filterFn='includesString'
          />
          <g.Column @id='region' @label='Region' @size={{110}} @sortable={{true}} />
          <g.Column
            @id='total'
            @label='Total'
            @size={{110}}
            @sortable={{true}}
            @format={{money}}
            @align='end'
          />
        </:columns>
        <:toolbar as |grid|>
          {{! The toolbar block gets the table of the grid. }}
          <div class='demo-controls demo-bar'>
            <Label for='customer-filter'>Customer contains</Label>
            <Input id='customer-filter' {{on 'input' this.filter}} />
            <span role='status' data-test-shown>{{shownOf grid.table}} orders</span>
          </div>
        </:toolbar>
      </LatticeGrid>
    </div>
  </template>
}
