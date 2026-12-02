import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, fillIn, find, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import EditingCells from 'docs-app/examples/editing-cells'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const control = () => find('.lt-overlay .lt-editor .fw-control') as HTMLInputElement

module('Example | editing-cells', function (hooks) {
  setupRenderingTest(hooks)

  test('Enter opens the editor, Enter saves, and Undo puts the value back', async function (assert) {
    await render(<template><EditingCells /></template>)
    await focus(cell(0, 'customer'))
    await triggerKeyEvent(cell(0, 'customer'), 'keydown', 'Enter')
    assert.dom('.lt-overlay .lt-editor').exists('the editor is open')
    assert.dom(control()).hasValue('Ada Lovelace')
    await a11yAudit()

    await fillIn(control(), 'Ada King')
    await triggerKeyEvent(control(), 'keydown', 'Enter')
    assert.dom(cell(0, 'customer')).hasText('Ada King')

    await click('[data-test-undo]')
    assert.dom(cell(0, 'customer')).hasText('Ada Lovelace')
    await click('[data-test-redo]')
    assert.dom(cell(0, 'customer')).hasText('Ada King')
    await a11yAudit()
  })

  test('Shift+arrows extend a range, and the summary adds the numbers', async function (assert) {
    await render(<template><EditingCells /></template>)
    await click(cell(0, 'total'))
    await triggerKeyEvent(cell(0, 'total'), 'keydown', 'ArrowDown', { shiftKey: true })
    assert.dom('[data-test-summary]').hasText('2 cells, sum 277')
    await a11yAudit()
  })
})
