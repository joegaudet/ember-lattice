// The quick filter: a search input that writes the global filter after a debounce.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { QuickFilter, quickFilterText, setAdvancedFilter } from '@ember-lattice/ui'
import { QuickFilterHarness } from '@ember-lattice/test-support'
import { makeOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | quick filter', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it writes the quick filter after the debounce, and keeps the advanced filter', async function (assert) {
    const table = makeOrders(40)
    setAdvancedFilter(table, { column: 'amount', op: 'lt', value: 200 })
    await render(<template><QuickFilter @table={{table}} @debounce={{20}} /></template>)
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
    const table = makeOrders(5)
    await render(<template><QuickFilter @table={{table}} /></template>)
    const search = QuickFilterHarness.named(ember())
    assert.strictEqual(await search.value(), '')
    table.setGlobalFilter({ quick: 'ben' })
    await settled()
    assert.strictEqual(await search.value(), 'ben')
    await a11yAuditChecked()
  })
})
