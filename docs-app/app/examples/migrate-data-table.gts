import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { createPaginatedRowModel, rowPaginationFeature } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridState } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)
const PAGE_SIZE = 10
const PAGE_COUNT = Math.ceil(orders.length / PAGE_SIZE)

// The grid has sorting and row selection. Pages need the pagination feature and its row model.
const features = { rowPaginationFeature, paginatedRowModel: createPaginatedRowModel() }

export default class MigrateDataTable extends Component {
  /** The page is table state. The app keeps it and gives it to the grid. */
  @tracked pageIndex = 0

  get state(): GridState {
    return { pagination: { pageIndex: this.pageIndex, pageSize: PAGE_SIZE } }
  }

  /** A new sort goes back to the first page. The app keeps the page of the grid. */
  onStateChange = (state: GridState) => {
    this.pageIndex = (state['pagination'] as { pageIndex: number }).pageIndex
  }

  get page() {
    return `Page ${this.pageIndex + 1} of ${PAGE_COUNT}`
  }
  previous = () => (this.pageIndex = Math.max(this.pageIndex - 1, 0))
  next = () => (this.pageIndex = Math.min(this.pageIndex + 1, PAGE_COUNT - 1))

  <template>
    <div class='demo'>
      <div class='demo-frame'>
        <LatticeGrid
          @data={{orders}}
          @getRowId={{orderId}}
          @features={{features}}
          @state={{this.state}}
          @onStateChange={{this.onStateChange}}
          @label='Payments'
          as |g|
        >
          <g.SelectionColumn />
          <g.Column @id='id' @label='Order' @size={{80}} @sortable={{true}} />
          <g.Column @id='customer' @label='Customer' @size={{180}} @sortable={{true}} />
          <g.Column
            @id='total'
            @label='Total'
            @size={{110}}
            @sortable={{true}}
            @format={{money}}
            @align='end'
          />
        </LatticeGrid>
      </div>
      <div class='demo-controls'>
        <Button
          @variant='outline'
          @size='sm'
          data-test-previous
          {{on 'click' this.previous}}
        >Previous</Button>
        <span role='status' data-test-page>{{this.page}}</span>
        <Button @variant='outline' @size='sm' data-test-next {{on 'click' this.next}}>Next</Button>
      </div>
    </div>
  </template>
}
