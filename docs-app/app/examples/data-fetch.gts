import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { InfiniteRowModel } from '@ember-lattice/data'
import { fetchDataSource } from '@ember-lattice/data-fetch'
import { evaluate, parseRowsRequest } from '@ember-lattice/protocol'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, ORDER_ALLOW_LIST, statusText } from './data/orders.ts'
import type { Order } from './data/orders.ts'

const ORDERS = makeOrders(500)

export default class DataFetch extends Component {
  @tracked lastBody = ''

  /**
   * A server in the page, so the example needs no network. It does what a Lattice server does:
   * it checks the request against the allow-list, then answers it.
   */
  server = (async (_url: RequestInfo | URL, init?: RequestInit) => {
    this.lastBody = String(init?.body)
    const parsed = parseRowsRequest(JSON.parse(this.lastBody), ORDER_ALLOW_LIST)
    if (!parsed.ok) return Response.json({ errors: parsed.errors }, { status: 400 })
    return Response.json(evaluate(parsed.value, ORDERS, ORDER_ALLOW_LIST))
  }) as typeof fetch

  source = fetchDataSource<Order>({
    url: '/orders/rows',
    fetch: this.server,
    getRowId: order => String(order.id),
  })

  // The grid makes the model from its table. A sort of a column goes to the server.
  rows = InfiniteRowModel.forGrid({ source: this.source, blockSize: 50 })

  get request() {
    return this.lastBody ? JSON.stringify(JSON.parse(this.lastBody), null, 2) : ''
  }

  <template>
    <div class='demo'>
      <div class='demo-frame'>
        <LatticeGrid @rowModel={{this.rows}} @label='Orders' as |g|>
          <g.Column @id='id' @label='Order' @size={{90}} @sortable={{true}} />
          <g.Column @id='customer' @label='Customer' @size={{180}} @sortable={{true}} />
          <g.Column @id='status' @label='Status' @size={{110}} @format={{statusText}} />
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
      <p>The last request body:</p>
      <pre class='demo-output' tabindex='0' data-test-request>{{this.request}}</pre>
    </div>
  </template>
}
