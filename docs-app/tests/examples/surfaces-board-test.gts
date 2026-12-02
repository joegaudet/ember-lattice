import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { find, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import SurfacesBoard from 'docs-app/examples/surfaces-board'

const press = (key: string) => triggerKeyEvent(document.activeElement!, 'keydown', key)
const live = () => find('.lt-board-live')!.textContent!.trim()

module('Example | surfaces-board', function (hooks) {
  setupRenderingTest(hooks)

  test('lanes by status; the keyboard moves a card to the next lane', async function (assert) {
    await render(<template><SurfacesBoard /></template>)
    assert.dom('.lt-board').hasAttribute('role', 'region').hasAria('label', 'Orders by status')
    assert.dom('.lt-board-lane[data-lane="new"] .lt-list').hasAttribute('role', 'listbox')

    await focus('.lt-board-lane[data-lane="new"] .lt-list-item[data-item-id="1"]')
    await press(' ')
    assert.true(live().startsWith('Picked up Order 1.'), live())
    await press('ArrowRight')
    await press(' ')
    assert.dom('.lt-board-lane[data-lane="packed"] .lt-list-item[data-item-id="1"]').exists()
    assert.dom('.lt-board-lane[data-lane="new"] .lt-list-item[data-item-id="1"]').doesNotExist()
    await a11yAudit()
  })
})
