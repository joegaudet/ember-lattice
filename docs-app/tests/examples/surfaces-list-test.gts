import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { findAll, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import SurfacesList from 'docs-app/examples/surfaces-list'

module('Example | surfaces-list', function (hooks) {
  setupRenderingTest(hooks)

  test('a virtual list of cards, with the ARIA of a list', async function (assert) {
    await render(<template><SurfacesList /></template>)
    assert
      .dom('.lt-list')
      .hasAttribute('role', 'list')
      .hasAria('label', 'Orders')
      .hasAttribute('data-lt-layout', 'cards')
    const items = findAll('.lt-list-item')
    assert.true(items.length > 1 && items.length < 200, `${items.length} of 200 cards render`)
    assert.dom('.lt-list-item[data-item-id="1"]').hasAria('setsize', '200')
    assert.dom('.lt-list-item[data-item-id="1"]').includesText('Ada Lovelace')
    await a11yAudit()
  })
})
