// The quick filter: a search input that writes the global filter after a debounce.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { QuickFilter, quickFilterText, setAdvancedFilter } from '@ember-lattice/ui'
import { QuickFilterHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { orderTable } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | quick filter', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it writes the quick filter after the debounce, and keeps the advanced filter', async function (assert) {
    const rows = orderRows(40)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <QuickFilter @table={{grid.table}} @debounce={{20}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    setAdvancedFilter(table, { column: 'amount', op: 'lt', value: 200 })
    await settled()
    const search = QuickFilterHarness.named(ember())
    assert.strictEqual(await search.label(), 'Search all columns')
    // The driver waits for settled(), and the test waiter holds settled() until the debounce ends.
    await search.search('ada')
    assert.strictEqual(quickFilterText(table), 'ada', 'the write is done')
    assert.deepEqual(
      table.getRowModel().rows.map(r => r.id),
      ['o0', 'o5', 'o10', 'o15'],
    )
    await a11yAuditChecked()
  })

  test('it shows the quick filter text of the table', async function (assert) {
    const rows = orderRows(5)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <QuickFilter @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const search = QuickFilterHarness.named(ember())
    assert.strictEqual(await search.value(), '')
    table.setGlobalFilter({ quick: 'ben' })
    await settled()
    assert.strictEqual(await search.value(), 'ben')
    await a11yAuditChecked()
  })
})
