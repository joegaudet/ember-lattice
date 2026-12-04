import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { Badge } from '@ember-joinery/ember'
import { arrayDataSource, InfiniteRowModel } from '@ember-lattice/data'
import type { DataSource } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import type { CopyRefusal } from '@ember-lattice/ember'
import { makeOrders, ORDER_ALLOW_LIST } from './data/orders.ts'
import type { Order } from './data/orders.ts'
import { makeServerRangeTable } from './data/server-table.ts'

/** The time of each request, so the rows load after the first copy. */
const LATENCY_MS = 300

export default class EditingCopyGuard extends Component {
  @tracked lastRefusal: CopyRefusal | null = null

  // 500 rows behind a slow server. A real app gives `fetchDataSource` here.
  inner = arrayDataSource(makeOrders(500), ORDER_ALLOW_LIST)

  source: DataSource<Order> = {
    capabilities: this.inner.capabilities,
    getRowId: row => this.inner.getRowId(row),
    getRows: async (request, signal) => {
      await new Promise(resolve => setTimeout(resolve, LATENCY_MS))
      return this.inner.getRows(request, signal)
    },
  }

  table = makeServerRangeTable()
  rows = new InfiniteRowModel({ source: this.source, table: this.table, blockSize: 100 })

  onCopyRefused = (reason: CopyRefusal) => {
    this.lastRefusal = reason
  }

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <span role='status' aria-label='Last refused copy'>
          Last refused copy:
          {{#if this.lastRefusal}}
            <Badge @variant='secondary'>{{this.lastRefusal}}</Badge>
          {{else}}
            none
          {{/if}}
        </span>
      </div>
      <div class='demo-frame'>
        <LatticeGrid
          @table={{this.table}}
          @rowModel={{this.rows}}
          @label='Orders'
          @copyLimit={{10000}}
          @onCopyRefused={{this.onCopyRefused}}
        />
      </div>
    </div>
  </template>
}
