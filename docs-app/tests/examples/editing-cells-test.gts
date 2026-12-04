import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role, text } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import EditingCells from 'docs-app/examples/editing-cells'

const button = (name: string) => createQuery(ember(), [], role('button', { name }))

module('Example | editing-cells', function (hooks) {
  setupRenderingTest(hooks)

  test('Enter opens the editor, Enter saves, and Undo puts the value back', async function (assert) {
    await render(<template><EditingCells /></template>)
    // `GridEditHarness` is a `GridHarness` with the edit actions. The editor control has the
    // column header label as its name.
    const grid = GridEditHarness.named(ember(), 'Orders')
    await grid.openEditor(0, 'customer')
    assert.true(await grid.isEditorOpen(), 'the editor is open')
    assert.strictEqual(await grid.editor('customer').inputValue(), 'Ada Lovelace')
    await a11yAuditChecked()

    await grid.editor('customer').fill('Ada King')
    await grid.editor('customer').press('Enter')
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada King')

    await button('Undo').click()
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada Lovelace')
    await button('Redo').click()
    await assert.harness(grid.cell(0, 'customer')).readsAs('Ada King')
    await a11yAuditChecked()
  })

  test('Shift+arrows extend a range, and the summary adds the numbers', async function (assert) {
    await render(<template><EditingCells /></template>)
    const grid = GridEditHarness.named(ember(), 'Orders')
    await grid.cell(0, 'total').click()
    await grid.extend('ArrowDown')
    await assert.harness(createQuery(ember(), [], text('2 cells, sum 277'))).isPresent()
    await a11yAuditChecked()
  })

  test('a range drag past the bottom edge scrolls, and the range grows with it', async function (assert) {
    await render(<template><EditingCells /></template>)
    const grid = GridEditHarness.named(ember(), 'Orders')
    const before = await grid.renderedRowIndexes()
    const box = await grid.self.boundingBox()
    // Hold the pointer under the grid: the grid scrolls at the edge (ADR 0029).
    await grid.dragRange(
      { rowIndex: 0, column: 'total' },
      { x: box.x + box.width / 2, y: box.y + box.height + 60 },
      { holdMs: 600 },
    )
    const after = await grid.renderedRowIndexes()
    assert.true((after[0] ?? 0) > (before[0] ?? 0), 'the grid scrolled')
    const summary = createQuery(ember(), [], text(/^\d+ cells, sum/))
    const cells = Number((await summary.text()).split(' ')[0])
    assert.true(cells > before.length, `the range has ${cells} cells`)
    await a11yAuditChecked()
  })
})
