import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import DataFetch from 'docs-app/examples/data-fetch'

module('Example | data-fetch', function (hooks) {
  setupRenderingTest(hooks)

  test('the grid sends RowsRequest v1, and a sort goes to the server', async function (assert) {
    await render(<template><DataFetch /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const request = createQuery(ember(), [], testId('request'))
    const requestBody = async () => JSON.parse(await request.text())
    await until(async () => (await request.text()) !== '', { message: 'the request' })
    await grid.cell(0, 'id').self.waitFor('visible', { timeout: 5000 })
    assert.strictEqual((await requestBody()).v, 1)
    assert.deepEqual((await requestBody()).range, { start: 0, end: 50 })
    assert.strictEqual(await grid.rowCount(), 500)

    const customer = grid.header('Customer')
    await customer.toggleSort()
    await until(async () => (await requestBody()).sort.length === 1, { message: 'the sort' })
    const sort = (await requestBody()).sort[0]
    assert.strictEqual(sort.column, 'customer')
    assert.strictEqual(sort.dir, (await customer.sort()) === 'ascending' ? 'asc' : 'desc')
    await a11yAuditChecked()
  })
})
