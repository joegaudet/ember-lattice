import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import Performance100k from 'docs-app/examples/performance-100k'

module('Example | performance-100k', function (hooks) {
  setupRenderingTest(hooks)

  test('100,000 rows and 30 columns, with only the cells in view in the DOM', async function (assert) {
    await render(<template><Performance100k /></template>)
    const grid = GridHarness.named(ember(), 'Big table')
    assert.strictEqual(await grid.rowCount(), 100000)
    assert.strictEqual(await grid.columnCount(), 30)
    const cells = await grid.renderedCellCount()
    assert.true(cells < 30 * 40, `${cells} cells in the DOM`)

    await grid.scrollToRow(50_000, { timeout: 5000 })
    await assert.harness(grid.cell(50_000, 'c0')).readsAs('50000')
    await a11yAuditChecked()
  })
})
