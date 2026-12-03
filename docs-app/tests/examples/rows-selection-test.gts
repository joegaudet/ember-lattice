import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import RowSelection from 'docs-app/examples/rows-selection'

module('Example | rows-selection', function (hooks) {
  setupRenderingTest(hooks)

  test('a checkbox, Space and Ctrl+A select rows', async function (assert) {
    await render(<template><RowSelection /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const selected = createQuery(ember(), [], testId('selected'))
    await grid.toggleRowSelection(0)
    assert.true(await grid.cell(0, 'customer').isSelected())
    await assert.harness(selected).readsAs('1 selected')

    const customer = grid.cell(1, 'customer')
    await customer.press(' ')
    await assert.harness(selected).readsAs('2 selected')

    await customer.press('A', { ctrlKey: true })
    await assert.harness(selected).readsAs('48 selected')

    await createQuery(ember(), [], testId('clear')).click()
    await assert.harness(selected).readsAs('0 selected')
    await a11yAuditChecked()
  })
})
