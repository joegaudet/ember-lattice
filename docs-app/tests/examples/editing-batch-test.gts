import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role, text } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import EditingBatch from 'docs-app/examples/editing-batch'

const button = (name: string) => createQuery(ember(), [], role('button', { name }))
// The count of staged values, in the status beside the buttons.
const staged = (count: number) => createQuery(ember(), [], text(`${count} staged`))

module('Example | editing-batch', function (hooks) {
  setupRenderingTest(hooks)

  test('edits are staged as dirty cells; Discard drops them', async function (assert) {
    await render(<template><EditingBatch /></template>)
    const grid = GridEditHarness.named(ember(), 'Orders')
    // `edit` opens the editor of the cell, types the value and presses Enter.
    await grid.edit(0, 'customer', 'Ada King')
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada King')
    assert.true(await grid.cell(0, 'customer').isDirty())
    await assert.harness(staged(1)).isPresent()

    await button('Discard').click()
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada Lovelace')
    assert.false(await grid.cell(0, 'customer').isDirty())
    await assert.harness(staged(0)).isPresent()
    await a11yAuditChecked()
  })

  test('Save all saves every staged value', async function (assert) {
    await render(<template><EditingBatch /></template>)
    const grid = GridEditHarness.named(ember(), 'Orders')
    await grid.edit(0, 'customer', 'Ada King')
    await grid.edit(1, 'customer', 'Grace Brewster')
    await assert.harness(staged(2)).isPresent()
    await button('Save all').click()
    await assert.harness(staged(0)).isPresent()
    await assert.harness(grid.cell(1, 'customer')).readsAs('Grace Brewster')
    assert.false(await grid.cell(1, 'customer').isDirty())
    await a11yAuditChecked()
  })
})
