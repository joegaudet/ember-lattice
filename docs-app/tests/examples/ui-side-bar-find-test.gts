import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, fillIn, find, render, triggerKeyEvent, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import SideBarFind from 'docs-app/examples/ui-side-bar-find'

module('Example | ui-side-bar-find', function (hooks) {
  setupRenderingTest(hooks)

  test('the side bar opens the columns panel beside the grid', async function (assert) {
    await render(<template><SideBarFind /></template>)
    assert.dom('.lt-grid-root > .lt-side-bar-region [role="tablist"]').exists()
    await click('[role="tab"][data-panel="columns"]')
    assert.dom('.lt-side-bar-region [role="tree"]').exists()
    await a11yAudit()
  })

  test('find marks the matches, and Enter goes to the next one', async function (assert) {
    await render(<template><SideBarFind /></template>)
    await fillIn('.lt-find input', 'Grace')
    assert.dom('.lt-find [role="status"]').hasText('1 of 25')
    await waitUntil(() => find('[data-row-id="2"] [data-column-id="customer"]'))
    assert
      .dom('[data-row-id="2"] [data-column-id="customer"]')
      .hasAttribute('data-find-match', 'current')
    await triggerKeyEvent('.lt-find input', 'keydown', 'Enter')
    assert.dom('.lt-find [role="status"]').hasText('2 of 25')
    await a11yAudit()
  })
})
