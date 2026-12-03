import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Input, Label } from '@ember-joinery/ember'
import {
  columnFilteringFeature,
  columnSizingFeature,
  constructTable,
  createFilteredRowModel,
  createSortedRowModel,
  emberReactivityBindings,
  filterFn_includesString,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnFilteringFeature,
  columnSizingFeature,
  rowSortingFeature,
  filteredRowModel: createFilteredRowModel(),
  sortedRowModel: createSortedRowModel(),
  filterFns: { includesString: filterFn_includesString },
  sortFns: { basic: sortFn_basic },
})

export default class SortFilter extends Component {
  table = constructTable({
    features,
    data: makeOrders(),
    getRowId: order => String(order.id),
    // Sort by region, then by total. Shift+click on a header adds a column to the sort.
    initialState: { sorting: [{ id: 'region', desc: false }] },
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80, sortFn: 'basic' },
      {
        id: 'customer',
        accessorKey: 'customer',
        header: 'Customer',
        size: 180,
        sortFn: 'basic',
        filterFn: 'includesString',
      },
      { id: 'region', accessorKey: 'region', header: 'Region', size: 110, sortFn: 'basic' },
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

  filter = (event: Event) => {
    this.table.getColumn('customer')?.setFilterValue((event.target as HTMLInputElement).value)
  }

  get shown() {
    return this.table.getRowModel().rows.length
  }

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <Label for='customer-filter'>Customer contains</Label>
        <Input id='customer-filter' {{on 'input' this.filter}} />
        <span role='status' data-test-shown>{{this.shown}} orders</span>
      </div>
      <div class='demo-frame'><LatticeGrid @table={{this.table}} @label='Orders' /></div>
    </div>
  </template>
}
