import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, fillIn, find, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import EditingBatch from 'docs-app/examples/editing-batch'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const control = () => find('.lt-overlay .lt-editor .fw-control') as HTMLInputElement

async function edit(row: number, column: string, value: string) {
  await focus(cell(row, column))
  await triggerKeyEvent(cell(row, column), 'keydown', 'Enter')
  await fillIn(control(), value)
  await triggerKeyEvent(control(), 'keydown', 'Enter')
}

module('Example | editing-batch', function (hooks) {
  setupRenderingTest(hooks)

  test('edits are staged as dirty cells; Discard drops them', async function (assert) {
    await render(<template><EditingBatch /></template>)
    await edit(0, 'customer', 'Ada King')
    assert.dom(cell(0, 'customer')).hasText('Ada King').hasAttribute('data-dirty')
    assert.dom('[data-test-dirty]').hasText('1 staged')

    await click('[data-test-discard]')
    assert.dom(cell(0, 'customer')).hasText('Ada Lovelace').doesNotHaveAttribute('data-dirty')
    assert.dom('[data-test-dirty]').hasText('0 staged')
    await a11yAudit()
  })

  test('Save all saves every staged value', async function (assert) {
    await render(<template><EditingBatch /></template>)
    await edit(0, 'customer', 'Ada King')
    await edit(1, 'customer', 'Grace Brewster')
    assert.dom('[data-test-dirty]').hasText('2 staged')
    await click('[data-test-commit]')
    assert.dom('[data-test-dirty]').hasText('0 staged')
    assert.dom(cell(1, 'customer')).hasText('Grace Brewster').doesNotHaveAttribute('data-dirty')
    await a11yAudit()
  })
})
