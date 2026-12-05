import Component from '@glimmer/component'
import { registerDestructor } from '@ember/destroyable'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { arrayDataSource, ViewportRowModel } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, ORDER_ALLOW_LIST, statusText } from './data/orders.ts'

export default class DataViewport extends Component {
  source = arrayDataSource(makeOrders(1000), ORDER_ALLOW_LIST)

  // The grid tells the source which rows are in view. The source pushes changes to those rows.
  makeRows = ViewportRowModel.forGrid({ source: this.source })

  /** The grid makes the model from its table. The live updates stop with the example. */
  rows = (table: object) => {
    const model = this.makeRows(table)
    registerDestructor(this, () => model.disconnect())
    return model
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
        <LatticeGrid @rowModel={{this.rows}} @label='Live orders' as |g|>
          <g.Column @id='id' @label='Order' @size={{90}} />
          <g.Column @id='customer' @label='Customer' @size={{180}} />
          <g.Column @id='status' @label='Status' @size={{110}} @format={{statusText}} />
          <g.Column @id='total' @label='Total' @size={{110}} @format={{money}} @align='end' />
        </LatticeGrid>
      </div>
    </div>
  </template>
}
