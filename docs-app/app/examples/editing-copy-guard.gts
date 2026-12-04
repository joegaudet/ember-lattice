import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Badge } from '@ember-joinery/ember'
import { arrayDataSource, InfiniteRowModel } from '@ember-lattice/data'
import type { DataSource } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import type { CopyRefusal } from '@ember-lattice/ember'
import { makeOrders, ORDER_ALLOW_LIST } from './data/orders.ts'
import type { Order } from './data/orders.ts'
import { makeServerRangeTable } from './data/server-table.ts'

export default class EditingCopyGuard extends Component {
  // 2,000 rows behind a slow server: each block takes 300 ms.
  inner = arrayDataSource(makeOrders(2_000), ORDER_ALLOW_LIST)
  source: DataSource<Order> = {
    capabilities: this.inner.capabilities,
    getRowId: row => this.inner.getRowId(row),
    getRows: (request, signal) =>
      new Promise<void>(resolve => setTimeout(resolve, 300)).then(() =>
        this.inner.getRows(request, signal),
      ),
  }

  table = makeServerRangeTable()
  rows = new InfiniteRowModel({ source: this.source, table: this.table, maxBlocks: 25 })

  @tracked status = 'Press Ctrl+A, then Ctrl+C.'

  /** The grid refuses a copy over rows that are not loaded, and loads them. */
  onCopyRefused = (reason: CopyRefusal) => {
    this.status = `Refused: ${reason}. Copy again when the rows load.`
  }

  /** The grid writes the clipboard first, so the event has the text here. */
  onCopy = (event: ClipboardEvent) => {
    const text = event.clipboardData?.getData('text/plain')
    if (text) this.status = `Copied ${text.split('\n').length.toLocaleString('en-US')} rows.`
  }

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <Badge @variant='outline' role='status' data-test-copy-status>{{this.status}}</Badge>
      </div>
      <div class='demo-frame' {{on 'copy' this.onCopy}}>
        <LatticeGrid
          @table={{this.table}}
          @rowModel={{this.rows}}
          @label='Orders'
          @onCopyRefused={{this.onCopyRefused}}
        />
      </div>
    </div>
  </template>
}
