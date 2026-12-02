import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import A11yKeyboard from 'docs-app/examples/a11y-keyboard'

const active = () => {
  const cell = document.activeElement!
  return [
    cell.closest('[role="row"]')?.getAttribute('aria-rowindex'),
    cell.getAttribute('aria-colindex'),
  ]
}
const press = (key: string, mods = {}) =>
  triggerKeyEvent(document.activeElement!, 'keydown', key, mods)

module('Example | a11y-keyboard', function (hooks) {
  setupRenderingTest(hooks)

  test('one tab stop, and the keys of the APG grid pattern', async function (assert) {
    await render(<template><A11yKeyboard /></template>)
    assert.strictEqual(findAll('.lt-grid [tabindex="0"]').length, 1, 'the grid has one tab stop')

    await focus('.lt-row[aria-rowindex="2"] [aria-colindex="1"]')
    await press('ArrowRight')
    await press('ArrowDown')
    assert.deepEqual(active(), ['3', '2'])
    await press('End')
    assert.deepEqual(active(), ['3', '4'])
    await press('Home')
    assert.deepEqual(active(), ['3', '1'])
    await press('End', { ctrlKey: true })
    assert.deepEqual(active(), ['49', '4'], 'Ctrl+End goes to the last cell')
    await press('Home', { ctrlKey: true })
    assert.deepEqual(active(), ['1', '1'], 'Ctrl+Home goes to the first header cell')
    await a11yAudit()
  })
})
