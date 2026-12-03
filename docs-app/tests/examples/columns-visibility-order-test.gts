import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, label, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import VisibilityOrder from 'docs-app/examples/columns-visibility-order'

module('Example | columns-visibility-order', function (hooks) {
  setupRenderingTest(hooks)

  test('a checkbox hides a column, and a button changes the order', async function (assert) {
    await render(<template><VisibilityOrder /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.columnCount(), 5)

    await createQuery(ember(), [], label('Region')).click()
    assert.strictEqual(await grid.columnCount(), 4)
    await assert.harness(grid.header('Region')).isAbsent()

    await createQuery(ember(), [], testId('total-first')).click()
    assert.deepEqual(await grid.columnIds(), ['total', 'id', 'customer', 'items'])
    await createQuery(ember(), [], testId('reset')).click()
    assert.deepEqual(await grid.columnIds(), ['id', 'customer', 'items', 'total'])
    await a11yAuditChecked()
  })
})
