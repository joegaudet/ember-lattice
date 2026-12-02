import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { fillIn, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import EditingRow from 'docs-app/examples/editing-row'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const field = (column: string) =>
  `.lt-overlay .lt-row-editor [data-column-id="${column}"] .fw-control`

module('Example | editing-row', function (hooks) {
  setupRenderingTest(hooks)

  test('Enter opens every field of the row, and Enter saves them all', async function (assert) {
    await render(<template><EditingRow /></template>)
    await focus(cell(0, 'customer'))
    await triggerKeyEvent(cell(0, 'customer'), 'keydown', 'Enter')
    assert.dom('.lt-overlay .lt-row-editor').hasAttribute('role', 'group')
    assert.strictEqual(findAll('.lt-row-editor .lt-row-editor-field').length, 3)
    assert.dom(field('customer')).isFocused()
    await a11yAudit()

    await fillIn(field('customer'), 'Ada King')
    await fillIn(field('total'), '500')
    await triggerKeyEvent(field('customer'), 'keydown', 'Enter')
    assert.dom('.lt-row-editor').doesNotExist()
    assert.dom(cell(0, 'customer')).hasText('Ada King')
    assert.dom(cell(0, 'total')).hasText('$500')
    await a11yAudit()
  })
})
