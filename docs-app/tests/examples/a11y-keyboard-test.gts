import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import A11yKeyboard from 'docs-app/examples/a11y-keyboard'

module('Example | a11y-keyboard', function (hooks) {
  setupRenderingTest(hooks)

  test('one tab stop, and the keys of the APG grid pattern', async function (assert) {
    await render(<template><A11yKeyboard /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.tabStopCount(), 1, 'the grid has one tab stop')

    await grid.cell(0, 'id').focus()
    await grid.press('ArrowRight')
    await grid.press('ArrowDown')
    assert.deepEqual(await grid.activeCell(), { rowIndex: 1, column: 'customer' })
    await grid.press('End')
    assert.deepEqual(await grid.activeCell(), { rowIndex: 1, column: 'total' })
    await grid.press('Home')
    assert.deepEqual(await grid.activeCell(), { rowIndex: 1, column: 'id' })
    await grid.press('End', { ctrlKey: true })
    assert.deepEqual(
      await grid.activeCell(),
      { rowIndex: 47, column: 'total' },
      'Ctrl+End goes to the last cell',
    )
    await grid.press('Home', { ctrlKey: true })
    assert.true(await grid.header('Order').isActive(), 'Ctrl+Home goes to the first header cell')
    assert.strictEqual(await grid.tabStopCount(), 1)
    await a11yAuditChecked()
  })
})
