// The quick filter: a search input that writes the global filter after a debounce.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { fillIn, render, settled } from '@ember/test-helpers'
import { QuickFilter, quickFilterText, setAdvancedFilter } from '@ember-lattice/ui'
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
    assert.dom('input[type="search"]').hasAria('label', 'Search all columns')
    // fillIn waits for settled(), and the test waiter holds settled() until the debounce ends.
    await fillIn('input[type="search"]', 'ada')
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
    assert.dom('input').hasValue('')
    table.setGlobalFilter({ quick: 'ben' })
    await settled()
    assert.dom('input').hasValue('ben')
    await a11yAuditChecked()
  })
})
