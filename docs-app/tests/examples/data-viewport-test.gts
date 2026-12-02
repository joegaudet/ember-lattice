import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, render, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import DataViewport from 'docs-app/examples/data-viewport'

const total = () => find('.lt-row[aria-rowindex="2"] [data-column-id="total"]')?.textContent?.trim()

module('Example | data-viewport', function (hooks) {
  setupRenderingTest(hooks)

  test('a pushed change updates the row in place', async function (assert) {
    await render(<template><DataViewport /></template>)
    await waitUntil(() => total() === '$120', { timeout: 5000 })
    assert.dom('.lt-grid').hasAria('rowcount', '1001')
    const row = find('.lt-row[aria-rowindex="2"]')

    await click('[data-test-tick]')
    await waitUntil(() => total() === '$125', { timeout: 5000 })
    assert.strictEqual(find('.lt-row[aria-rowindex="2"]'), row, 'the same row element')
    await a11yAudit()
  })
})
