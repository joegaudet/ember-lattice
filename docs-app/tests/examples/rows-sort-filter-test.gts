import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, label, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import SortFilter from 'docs-app/examples/rows-sort-filter'

module('Example | rows-sort-filter', function (hooks) {
  setupRenderingTest(hooks)

  test('the first sort is by region, and Shift+click adds the total', async function (assert) {
    await render(<template><SortFilter /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.header('Region').sort(), 'ascending')
    await assert.harness(grid.cell(0, 'region')).readsAs('East')

    await grid.header('Total').toggleSort({ shiftKey: true })
    assert.strictEqual(await grid.header('Region').sort(), 'ascending')
    assert.strictEqual(await grid.header('Total').sort(), 'descending')
    await a11yAuditChecked()
  })

  test('the filter keeps the rows whose customer contains the text', async function (assert) {
    await render(<template><SortFilter /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const shown = createQuery(ember(), [], testId('shown'))
    await assert.harness(shown).readsAs('48 orders')
    await createQuery(ember(), [], label('Customer contains')).fill('grace')
    await assert.harness(shown).readsAs('6 orders')
    assert.strictEqual(await grid.rowCount(), 6)
    await assert.harness(grid.cell(0, 'customer')).readsAs('Grace Hopper')
    await a11yAuditChecked()
  })
})
