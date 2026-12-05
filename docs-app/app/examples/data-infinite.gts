import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { arrayDataSource, InfiniteRowModel } from '@ember-lattice/data'
import type { DataSource } from '@ember-lattice/data'
import type { RowsRequest } from '@ember-lattice/protocol'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money, ORDER_ALLOW_LIST, statusText } from './data/orders.ts'
import type { Order } from './data/orders.ts'

export default class DataInfinite extends Component {
  @tracked requests: RowsRequest[] = []

  // 10,000 rows behind the interface of a server. A real app gives `fetchDataSource` here.
  inner = arrayDataSource(makeOrders(10_000), ORDER_ALLOW_LIST)

  /** The same source, with a log of each request, so the example can show them. */
  source: DataSource<Order> = {
    capabilities: this.inner.capabilities,
    getRowId: row => this.inner.getRowId(row),
    getRows: (request, signal) => {
      this.requests = [...this.requests, request]
      return this.inner.getRows(request, signal)
    },
  }

  // The grid makes its table from the declarations, then the model from the table. With a row
  // model, the table is in manual mode: the source sorts and filters the rows.
  rows = InfiniteRowModel.forGrid({ source: this.source, blockSize: 100, maxBlocks: 10 })

  get lastRange() {
    const range = this.requests.at(-1)?.range
    return range && 'start' in range ? `rows ${range.start} to ${range.end}` : 'none yet'
  }

  <template>
    <div class='demo'>
      <p role='status' data-test-requests>
        {{this.requests.length}}
        requests. The last request:
        {{this.lastRange}}.
      </p>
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
    </div>
  </template>
}
