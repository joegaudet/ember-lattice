import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import StateViews from 'docs-app/examples/state-views'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`

module('Example | state-views', function (hooks) {
  setupRenderingTest(hooks)

  test('the sort and the hidden column come back after a reload', async function (assert) {
    await render(<template><StateViews /></template>)
    await click(header('total'))
    await click('[data-test-hide]')
    const sort = find(header('total'))!.getAttribute('aria-sort')
    assert.dom(header('customer')).doesNotExist()

    await click('[data-test-reload]')
    assert.dom(header('total')).hasAria('sort', sort!, 'the sort is back')
    assert.dom(header('customer')).doesNotExist('the column is still hidden')
    const saved = JSON.parse(find('[data-test-saved]')!.textContent!)
    assert.deepEqual(saved.columnVisibility, { customer: false })
    assert.strictEqual(saved.sorting[0].id, 'total')
    await a11yAudit()
  })
})
