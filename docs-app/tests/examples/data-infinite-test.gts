import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { find, render, scrollTo, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import DataInfinite from 'docs-app/examples/data-infinite'

const text = (aria: number, id: string) =>
  find(`.lt-row[aria-rowindex="${aria}"] [data-column-id="${id}"]`)?.textContent?.trim()

module('Example | data-infinite', function (hooks) {
  setupRenderingTest(hooks)

  test('blocks of 100 rows load as the grid scrolls', async function (assert) {
    await render(<template><DataInfinite /></template>)
    await waitUntil(() => text(2, 'id') === '1', { timeout: 5000 })
    assert.dom('.lt-grid').hasAria('rowcount', '10001', 'the count comes from the source')
    assert.dom('[data-test-requests]').includesText('rows 0 to 100')

    await scrollTo('.lt-scroller', 0, 5000 * 32)
    await waitUntil(() => find('[data-test-requests]')?.textContent?.includes('rows 5000'), {
      timeout: 5000,
    })
    assert.dom('[data-test-requests]').includesText('rows 5000 to 5100')
    await a11yAudit()
  })
})
