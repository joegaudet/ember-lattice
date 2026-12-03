import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import {
  ColumnMenuHarness,
  FloatingFilterHarness,
  GridHarness,
  QuickFilterHarness,
  StatusBarHarness,
} from '@ember-lattice/test-support'
import UiFilters from 'docs-app/examples/ui-filters'
import { makeOrders } from 'docs-app/examples/data/orders'

module('Example | ui-filters', function (hooks) {
  setupRenderingTest(hooks)

  test('the floating filter takes an op prefix, and the status bar counts', async function (assert) {
    await render(<template><UiFilters /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const statusBar = new StatusBarHarness(ember())
    assert.strictEqual(await statusBar.total(), 'Total: 48')

    await FloatingFilterHarness.named(ember(), 'Total', grid).enter('>= 400')
    const expected = makeOrders().filter(order => order.total >= 400).length
    assert.strictEqual(await statusBar.filtered(), `Filtered: ${expected}`)
    await a11yAuditChecked()
  })

  test('the quick filter searches every column', async function (assert) {
    await render(<template><UiFilters /></template>)
    await QuickFilterHarness.named(ember(), 'Search the orders').search('hopper')
    assert.strictEqual(await new StatusBarHarness(ember()).filtered(), 'Filtered: 6')
    await a11yAuditChecked()
  })

  test('the column menu opens from the header slot', async function (assert) {
    await render(<template><UiFilters /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const columnMenu = ColumnMenuHarness.named(ember(), 'Region', grid)
    assert.false(await columnMenu.isTabStop())
    const menu = await columnMenu.open()
    assert.true(await menu.isOpen())
    await a11yAuditChecked()
  })
})
