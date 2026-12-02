import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import MigrateDataTable from 'docs-app/examples/migrate-data-table'

module('Example | migrate-data-table', function (hooks) {
  setupRenderingTest(hooks)

  test('pages of 10 rows, as the data table had, in a virtual grid', async function (assert) {
    await render(<template><MigrateDataTable /></template>)
    const grid = GridHarness.named(ember(), 'Payments')
    const page = createQuery(ember(), [], testId('page'))
    await assert.harness(page).readsAs('Page 1 of 5')
    assert.strictEqual(await grid.rowCount(), 10)
    await createQuery(ember(), [], testId('next')).click()
    await assert.harness(page).readsAs('Page 2 of 5')
    await assert.harness(grid.cell(0, 'id')).readsAs('11')
    await a11yAuditChecked()
  })
})
