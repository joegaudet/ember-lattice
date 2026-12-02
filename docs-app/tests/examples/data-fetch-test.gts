import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, render, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import DataFetch from 'docs-app/examples/data-fetch'

const requestBody = () => JSON.parse(find('[data-test-request]')!.textContent!)

module('Example | data-fetch', function (hooks) {
  setupRenderingTest(hooks)

  test('the grid sends RowsRequest v1, and a sort goes to the server', async function (assert) {
    await render(<template><DataFetch /></template>)
    await waitUntil(() => find('[data-test-request]')?.textContent?.trim(), { timeout: 5000 })
    await waitUntil(() => find('.lt-row[aria-rowindex="2"] [data-column-id="id"]'), {
      timeout: 5000,
    })
    assert.strictEqual(requestBody().v, 1)
    assert.deepEqual(requestBody().range, { start: 0, end: 50 })
    assert.dom('.lt-grid').hasAria('rowcount', '501')

    await click('.lt-header-cell[data-column-id="customer"]')
    await waitUntil(() => requestBody().sort.length === 1, { timeout: 5000 })
    assert.strictEqual(requestBody().sort[0].column, 'customer')
    assert.strictEqual(
      requestBody().sort[0].dir,
      find('.lt-header-cell[data-column-id="customer"]')!.getAttribute('aria-sort') === 'ascending'
        ? 'asc'
        : 'desc',
    )
    await a11yAudit()
  })
})
