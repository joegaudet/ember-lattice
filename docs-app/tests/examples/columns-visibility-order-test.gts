import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, findAll, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import VisibilityOrder from 'docs-app/examples/columns-visibility-order'

const headerIds = () =>
  findAll('.lt-header-row:last-child .lt-header-cell').map(h => h.getAttribute('data-column-id'))

module('Example | columns-visibility-order', function (hooks) {
  setupRenderingTest(hooks)

  test('a checkbox hides a column, and a button changes the order', async function (assert) {
    await render(<template><VisibilityOrder /></template>)
    assert.dom('.lt-grid').hasAria('colcount', '5')

    await click('input[data-column="region"]')
    assert.dom('.lt-grid').hasAria('colcount', '4')
    assert.dom('.lt-header-cell[data-column-id="region"]').doesNotExist()

    await click('[data-test-total-first]')
    assert.deepEqual(headerIds(), ['total', 'id', 'customer', 'items'])
    await click('[data-test-reset]')
    assert.deepEqual(headerIds(), ['id', 'customer', 'items', 'total'])
    await a11yAudit()
  })
})
