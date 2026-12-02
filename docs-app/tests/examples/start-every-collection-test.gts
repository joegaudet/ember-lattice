import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import EveryCollection from 'docs-app/examples/start-every-collection'

const press = (key: string) => triggerKeyEvent(document.activeElement!, 'keydown', key)
const viewButton = (name: string) =>
  [...document.querySelectorAll('button')].find(b => b.textContent?.trim() === name)!

module('Example | start-every-collection', function (hooks) {
  setupRenderingTest(hooks)

  test('one data set shows as a table, a list and a board', async function (assert) {
    await render(<template><EveryCollection /></template>)
    assert.dom('.lt-grid').hasAttribute('role', 'grid').hasAria('rowcount', '25')
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="status"]').hasText('New')

    await click(viewButton('List'))
    assert.dom('.lt-grid').doesNotExist()
    assert.dom('.lt-list').hasAttribute('role', 'list').hasAria('label', 'Orders')
    assert.dom('.lt-list-item[data-item-id="1"]').includesText('Order 1: Ada Lovelace')
    await a11yAudit()

    await click(viewButton('Board'))
    assert.dom('.lt-board-lane').exists({ count: 3 })
    assert.dom('.lt-board-lane[data-lane="new"] .lt-board-lane-title').includesText('8')
    await a11yAudit()
  })

  test('a move on the board changes the status in the table', async function (assert) {
    await render(<template><EveryCollection /></template>)
    await click(viewButton('Board'))
    await focus('.lt-board-lane[data-lane="new"] .lt-list-item[data-item-id="1"]')
    await press(' ')
    await press('ArrowRight')
    await press(' ')
    assert.dom('.lt-board-lane[data-lane="packed"] .lt-board-lane-title').includesText('9')

    await click(viewButton('Table'))
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="status"]').hasText('Packed')
    assert.ok(find('.lt-grid'))
    await a11yAudit()
  })
})
