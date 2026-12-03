import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import StateViews from 'docs-app/examples/state-views'

module('Example | state-views', function (hooks) {
  setupRenderingTest(hooks)

  test('the sort and the hidden column come back after a reload', async function (assert) {
    await render(<template><StateViews /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    await grid.header('Total').toggleSort()
    await createQuery(ember(), [], testId('hide')).click()
    const sort = await grid.header('Total').sort()
    await assert.harness(grid.header('Customer')).isAbsent()

    await createQuery(ember(), [], testId('reload')).click()
    assert.strictEqual(await grid.header('Total').sort(), sort, 'the sort is back')
    await assert.harness(grid.header('Customer')).isAbsent('the column is still hidden')
    const saved = JSON.parse(await createQuery(ember(), [], testId('saved')).text())
    assert.deepEqual(saved.columnVisibility, { customer: false })
    assert.strictEqual(saved.sorting[0].id, 'total')
    await a11yAuditChecked()
  })
})
