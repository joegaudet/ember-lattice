import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import SurfacesGrid from 'docs-app/examples/surfaces-grid'

module('Example | surfaces-grid', function (hooks) {
  setupRenderingTest(hooks)

  test('1,000 rows, with only the rows in view in the DOM', async function (assert) {
    await render(<template><SurfacesGrid /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.rowCount(), 1000)
    assert.strictEqual(await grid.columnCount(), 7)
    const rendered = (await grid.renderedRowIndexes()).length
    assert.true(rendered > 3 && rendered < 60, `${rendered} rows in the DOM`)
    assert.strictEqual(await grid.header('Order').isPinned(), 'start')
    await a11yAuditChecked()
  })

  test('a header click sorts, and Space selects the row', async function (assert) {
    await render(<template><SurfacesGrid /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    await grid.header('Total').toggleSort()
    assert.strictEqual(await grid.header('Total').sort(), 'descending')
    await assert.harness(grid.cell(0, 'total')).readsAs('$519')

    const customer = grid.cell(0, 'customer')
    await customer.press(' ')
    assert.true(await customer.isSelected())
    await a11yAuditChecked()
  })
})
