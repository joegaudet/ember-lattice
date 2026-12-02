import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import GroupsPinning from 'docs-app/examples/columns-groups-pinning'

module('Example | columns-groups-pinning', function (hooks) {
  setupRenderingTest(hooks)

  test('a group header row, and pinned columns at both ends', async function (assert) {
    await render(<template><GroupsPinning /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.headerRowCount(), 2, 'the group row and the leaf row')
    // "Customer" is the group header; its leaf columns are "Name" and "Region".
    await assert.harness(grid.header('Customer')).isPresent()
    assert.strictEqual(await grid.header('Order').isPinned(), 'start')
    assert.strictEqual(await grid.header('Total').isPinned(), 'end')
    assert.strictEqual(await grid.header('Name').isPinned(), null)
    await a11yAuditChecked()
  })

  test('the separator resizes a column by 10 px with the arrow keys', async function (assert) {
    await render(<template><GroupsPinning /></template>)
    const name = GridHarness.named(ember(), 'Orders').header('Name')
    assert.strictEqual(await name.resizeValue(), 180)
    await name.resizeWithKey('ArrowRight')
    assert.strictEqual(await name.resizeValue(), 190)
    assert.strictEqual(await name.width(), 190)
    await a11yAuditChecked()
  })
})
