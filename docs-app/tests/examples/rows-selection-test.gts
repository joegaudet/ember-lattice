import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import RowSelection from 'docs-app/examples/rows-selection'

const row = (aria: number) => `.lt-row[aria-rowindex="${aria}"]`

module('Example | rows-selection', function (hooks) {
  setupRenderingTest(hooks)

  test('a checkbox, Space and Ctrl+A select rows', async function (assert) {
    await render(<template><RowSelection /></template>)
    await click(`${row(2)} [role="checkbox"]`)
    assert.dom(row(2)).hasAria('selected', 'true')
    assert.dom('[data-test-selected]').hasText('1 selected')

    await triggerKeyEvent(`${row(3)} [data-column-id="customer"]`, 'keydown', ' ')
    assert.dom('[data-test-selected]').hasText('2 selected')

    await triggerKeyEvent(`${row(3)} [data-column-id="customer"]`, 'keydown', 'A', {
      ctrlKey: true,
    })
    assert.dom('[data-test-selected]').hasText('48 selected')

    await click('[data-test-clear]')
    assert.dom('[data-test-selected]').hasText('0 selected')
    await a11yAudit()
  })
})
