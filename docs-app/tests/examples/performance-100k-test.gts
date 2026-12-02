import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { find, findAll, render, scrollTo, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import Performance100k from 'docs-app/examples/performance-100k'

module('Example | performance-100k', function (hooks) {
  setupRenderingTest(hooks)

  test('100,000 rows and 30 columns, with only the cells in view in the DOM', async function (assert) {
    await render(<template><Performance100k /></template>)
    assert.dom('.lt-grid').hasAria('rowcount', '100001').hasAria('colcount', '30')
    const cells = findAll('.lt-body .lt-cell').length
    assert.true(cells < 30 * 40, `${cells} cells in the DOM`)

    await scrollTo('.lt-scroller', 0, 50_000 * 32)
    await waitUntil(() => find('.lt-row[aria-rowindex="50002"]'), { timeout: 5000 })
    assert.dom('.lt-row[aria-rowindex="50002"] [data-column-id="c0"]').hasText('50000')
    await a11yAudit()
  })
})
