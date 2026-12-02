import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import FirstGrid from 'docs-app/examples/start-first-grid'

module('Example | start-first-grid', function (hooks) {
  setupRenderingTest(hooks)

  test('the grid shows the orders with the ARIA of a grid', async function (assert) {
    await render(<template><FirstGrid /></template>)
    assert
      .dom('.lt-grid')
      .hasAttribute('role', 'grid')
      .hasAria('label', 'Orders')
      .hasAria('rowcount', '49', '48 orders and the header row')
      .hasAria('colcount', '3')
    assert.dom('.lt-header-cell[aria-colindex="2"]').includesText('Customer')
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="customer"]').hasText('Ada Lovelace')
    await a11yAudit()
  })
})
