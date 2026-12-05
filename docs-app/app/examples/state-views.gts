import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridStateHandle } from '@ember-lattice/ember'
import { localStore, persistGridState } from '@ember-lattice/state'
import type { Persistence } from '@ember-lattice/state'
import { makeOrders, money } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const orders = makeOrders()
const orderId = (order: Order) => String(order.id)

/** localStorage for this page only, so the example leaves nothing in your browser. */
class MemoryStorage {
  items = new Map<string, string>()
  getItem = (key: string) => this.items.get(key) ?? null
  setItem = (key: string, value: string) => void this.items.set(key, value)
  removeItem = (key: string) => void this.items.delete(key)
}

export default class StateViews extends Component {
  storage = new MemoryStorage()
  /** The grid handle. The grid gives it the table that it makes from its declarations. */
  @tracked host = LatticeGrid.stateHost()
  @tracked saved = ''
  persist: Persistence = this.connect()

  constructor(owner: unknown, args: object) {
    super(owner as never, args as never)
    registerDestructor(this, () => this.persist.stop())
  }

  /** Call it before the grid renders, so a stored state applies before the first paint. */
  connect() {
    return persistGridState(this.host, {
      key: 'orders',
      stores: [localStore({ storage: this.storage })],
    })
  }

  /** One handle makes one grid. A new handle makes a new grid. */
  get hosts(): GridStateHandle[] {
    return [this.host]
  }

  /** A new grid, as after a page reload: it gets its state back from the store. */
  reload = async () => {
    await this.persist.flush()
    this.persist.stop()
    this.saved = this.storage.getItem('lattice:orders') ?? ''
    this.host = LatticeGrid.stateHost()
    this.persist = this.connect()
  }

  /** An action gets the table of the grid from the handle. */
  hideCustomer = () =>
    this.host.table?.setColumnVisibility?.(visibility => ({ ...visibility, customer: false }))

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <Button @variant='outline' @size='sm' data-test-hide {{on 'click' this.hideCustomer}}>Hide
          Customer</Button>
        <Button @size='sm' data-test-reload {{on 'click' this.reload}}>Reload the grid</Button>
      </div>
      {{#each this.hosts key='@identity' as |host|}}
        <div class='demo-frame'>
          <LatticeGrid
            @data={{orders}}
            @getRowId={{orderId}}
            @stateHost={{host}}
            @label='Orders'
            as |g|
          >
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
      {{/each}}
      <p>The stored state:</p>
      <pre class='demo-output' tabindex='0' data-test-saved>{{this.saved}}</pre>
    </div>
  </template>
}
