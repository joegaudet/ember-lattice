import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import FirstGrid from 'docs-app/examples/start-first-grid'

module('Example | start-first-grid', function (hooks) {
  setupRenderingTest(hooks)

  test('the grid shows the orders with the ARIA of a grid', async function (assert) {
    await render(<template><FirstGrid /></template>)
    // `named` finds the grid by its role and its accessible name.
    const grid = GridHarness.named(ember(), 'Orders')
    await assert.harness(grid).isPresent()
    assert.strictEqual(await grid.rowCount(), 48, '48 orders')
    assert.strictEqual(await grid.columnCount(), 3)
    await assert.harness(grid.headers().nth(1)).readsAs(/Customer/)
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada Lovelace')
    await a11yAuditChecked()
  })
})
