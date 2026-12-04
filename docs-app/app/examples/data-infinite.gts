import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { arrayDataSource, InfiniteRowModel } from '@ember-lattice/data'
import type { DataSource } from '@ember-lattice/data'
import type { RowsRequest } from '@ember-lattice/protocol'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, ORDER_ALLOW_LIST } from './data/orders.ts'
import type { Order } from './data/orders.ts'
import { makeServerRangeTable } from './data/server-table.ts'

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

  // Cell ranges: Shift+click extends a range, also across rows that are not loaded.
  table = makeServerRangeTable()
  rows = new InfiniteRowModel({
    source: this.source,
    table: this.table,
    blockSize: 100,
    maxBlocks: 10,
  })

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
        <LatticeGrid @table={{this.table}} @rowModel={{this.rows}} @label='Orders' />
      </div>
    </div>
  </template>
}
