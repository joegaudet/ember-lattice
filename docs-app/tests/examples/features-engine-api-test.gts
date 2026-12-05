import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness, ListHarness } from '@ember-lattice/test-support'
import EngineApi from 'docs-app/examples/features-engine-api'

module('Example | features-engine-api', function (hooks) {
  setupRenderingTest(hooks)

  test('a grid and a list show one table, and a sort in the grid sorts the list', async function (assert) {
    await render(<template><EngineApi /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const list = ListHarness.named(ember(), 'Orders by the sort of the grid')
    assert.strictEqual(await grid.rowCount(), 12)
    assert.strictEqual(await list.itemCount(), 12)
    // The first sort of the table: the total, the largest first.
    assert.strictEqual(await grid.header('Total').sort(), 'descending')
    await assert.harness(grid.cell(0, 'total')).readsAs('$490')
    assert.deepEqual((await list.renderedItemIds()).slice(0, 3), ['11', '10', '9'])

    // A click on a header changes the sort of the table. The list follows.
    await grid.header('Customer').toggleSort()
    assert.strictEqual(await grid.header('Customer').sort(), 'ascending')
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada Lovelace')
    assert.deepEqual((await list.renderedItemIds()).slice(0, 2), ['1', '9'])
    await a11yAuditChecked()
  })
})
