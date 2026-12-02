import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  constructTable,
  createPaginatedRowModel,
  createSortedRowModel,
  emberReactivityBindings,
  rowPaginationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

// The same TanStack v9 words as @ember-joinery/data-table: features, row models, column defs.
const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  rowPaginationFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  paginatedRowModel: createPaginatedRowModel(),
  sortFns: { basic: sortFn_basic },
})

export default class MigrateDataTable extends Component {
  table = constructTable({
    features,
    data: makeOrders(),
    getRowId: order => String(order.id),
    initialState: { pagination: { pageIndex: 0, pageSize: 10 } },
    columns: [
      selectionColumn(),
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80, sortFn: 'basic' },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180, sortFn: 'basic' },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 110,
        sortFn: 'basic',
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })

  get page() {
    return `Page ${this.table.atoms.pagination.get().pageIndex + 1} of ${this.table.getPageCount()}`
  }
  previous = () => this.table.previousPage()
  next = () => this.table.nextPage()

  <template>
    <div class='demo'>
      <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Payments' /></div>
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
