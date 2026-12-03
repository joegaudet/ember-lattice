// Editing: ranges and the clipboard with a `@rowModel` (server rows, contract section 9). The
// grid owns the range. A copy takes the loaded rows; a paste into rows that are not loaded is
// refused, and the live region says so.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow, GridRowModel } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

/** Ten rows, and only the first five are loaded. */
function halfLoaded(rows: () => ReadonlyArray<GridRow>): GridRowModel {
  return {
    rowCount: 10,
    displayCount: 10,
    rowAt: (index: number) => (index < 5 ? rows()[index] : undefined),
    setRange: () => {},
  }
}

module('Editing | ranges with server rows', function (hooks) {
  setupRenderingTest(hooks)

  test('Shift+arrows make a range over the loaded rows; a paste into unloaded rows is refused', async function (assert) {
    const { table, onCellEdit, data } = makeEditTable(5)
    const model = halfLoaded(() => table.getRowModel().rows)
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @rowModel={{model}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
        />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    await grid.extend('ArrowRight')
    assert.strictEqual(await grid.self.attribute('aria-multiselectable'), 'true')
    assert.strictEqual((await grid.rangeCells()).length, 6, 'a 3 by 2 range')
    const copied = await grid.copy()
    assert.strictEqual(copied.text, 'Item 0\t10\nItem 1\t20\nItem 2\t30')

    await grid.press('ArrowDown')
    await grid.press('ArrowDown')
    await grid.press('ArrowDown')
    assert.strictEqual((await grid.rangeCells()).length, 1, 'a move ends the range')
    await grid.paste('A\nB\nC')
    assert.strictEqual(await grid.liveMessage(), 'Paste refused: some rows are not loaded.')
    assert.deepEqual(
      data().map(item => item.name),
      ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4'],
      'no value is written',
    )
    await grid.paste('A\nB')
    assert.deepEqual(
      data().map(item => item.name),
      ['Item 0', 'Item 1', 'Item 2', 'A', 'B'],
      'a paste into loaded rows is written',
    )
    await a11yAuditChecked()
  })
})
