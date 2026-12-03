import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { gridState, localStore, persistGridState } from '@ember-lattice/state'
import type { Persistence } from '@ember-lattice/state'
import { makeOrders, money } from './data/orders.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  columnVisibilityFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

const makeTable = () =>
  constructTable({
    features,
    data: makeOrders(),
    getRowId: order => String(order.id),
    columns: [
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

/** localStorage for this page only, so the example leaves nothing in your browser. */
class MemoryStorage {
  items = new Map<string, string>()
  getItem = (key: string) => this.items.get(key) ?? null
  setItem = (key: string, value: string) => void this.items.set(key, value)
  removeItem = (key: string) => void this.items.delete(key)
}

export default class StateViews extends Component {
  storage = new MemoryStorage()
  @tracked table = makeTable()
  @tracked saved = ''
  persist: Persistence = this.connect()

  constructor(owner: unknown, args: object) {
    super(owner as never, args as never)
    registerDestructor(this, () => this.persist.stop())
  }

  /** Call it before the grid renders, so a stored state applies before the first read. */
  connect() {
    return persistGridState(this.table, {
      key: 'orders',
      stores: [localStore({ storage: this.storage })],
    })
  }

  get tables() {
    return [this.table]
  }

  /** A new table, as after a page reload: it gets its state back from the store. */
  reload = async () => {
    await this.persist.flush()
    this.persist.stop()
    this.saved = this.storage.getItem('lattice:orders') ?? ''
    this.table = makeTable()
    this.persist = this.connect()
  }

  hideCustomer = () => this.table.getColumn('customer')?.toggleVisibility(false)

  get state() {
    return JSON.stringify(gridState(this.table))
  }

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <Button @variant='outline' @size='sm' data-test-hide {{on 'click' this.hideCustomer}}>Hide
          Customer</Button>
        <Button @size='sm' data-test-reload {{on 'click' this.reload}}>Reload the grid</Button>
      </div>
      {{#each this.tables key='@identity' as |table|}}
        <div class='demo-frame'><LatticeGrid @table={{table}} @label='Orders' /></div>
      {{/each}}
      <p>The stored state:</p>
      <pre class='demo-output' tabindex='0' data-test-saved>{{this.saved}}</pre>
    </div>
  </template>
}
