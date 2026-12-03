import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness, RowEditorHarness } from '@ember-lattice/test-support'
import EditingRow from 'docs-app/examples/editing-row'

module('Example | editing-row', function (hooks) {
  setupRenderingTest(hooks)

  test('Enter opens every field of the row, and Enter saves them all', async function (assert) {
    await render(<template><EditingRow /></template>)
    const grid = GridEditHarness.named(ember(), 'Orders')
    await grid.openEditor(0, 'customer')
    // The row editor is a group named "Edit row 1". Each field has its column label as its name.
    const row = RowEditorHarness.named(ember(), 'Edit row 1')
    await assert.harness(row).isPresent()
    assert.strictEqual((await row.fieldNames()).length, 3)
    assert.strictEqual(await row.focusedField(), 'Customer')
    await a11yAuditChecked()

    await row.fill('Customer', 'Ada King')
    await row.fill('Total', '500')
    await row.save('Customer')
    await assert.harness(row).isAbsent()
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada King')
    await assert.harness(grid.cell(0, 'total')).readsAs('$500')
    await a11yAuditChecked()
  })
})
