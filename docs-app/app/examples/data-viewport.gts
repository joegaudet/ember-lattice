import Component from '@glimmer/component'
import { registerDestructor } from '@ember/destroyable'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { arrayDataSource, ViewportRowModel } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, ORDER_ALLOW_LIST } from './data/orders.ts'
import { makeServerTable } from './data/server-table.ts'

export default class DataViewport extends Component {
  source = arrayDataSource(makeOrders(1000), ORDER_ALLOW_LIST)
  table = makeServerTable()
  // The grid tells the source which rows are in view. The source pushes changes to those rows.
  rows = new ViewportRowModel({ source: this.source, table: this.table })

  constructor(owner: unknown, args: object) {
    super(owner as never, args as never)
    registerDestructor(this, () => this.rows.disconnect())
  }

  /** What a server does on a live change: it pushes a transaction to its clients. */
  tick = () => {
    const order = this.source.rows[0]!
    this.source.push({ v: 1, update: [{ ...order, total: order.total + 5 }] })
  }

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <Button @variant='outline' data-test-tick {{on 'click' this.tick}}>Push a change to order 1</Button>
      </div>
      <div class='demo-frame'>
        <LatticeGrid @table={{this.table}} @rowModel={{this.rows}} @label='Live orders' />
      </div>
    </div>
  </template>
}
