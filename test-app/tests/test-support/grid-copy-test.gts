// GridHarness.copy() and GridHarness.liveMessage() on a real LatticeGrid (ADR 0028): a copy of
// loaded cells gives the text, and a refused copy gives the reason and writes nothing.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow, GridRowModel } from '@ember-lattice/ember'
import { GridHarness } from '@ember-lattice/test-support'
import { makeEditTable } from 'test-app/editing/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

install(QUnit)

/** Ten rows, and only the first five are loaded. */
function halfLoaded(rows: () => ReadonlyArray<GridRow>): GridRowModel {
  return {
    rowCount: 10,
    displayCount: 10,
    rowAt: (index: number) => (index < 5 ? rows()[index] : undefined),
    setRange: () => {},
  }
}

module('Test support | GridHarness copy', function (hooks) {
  setupRenderingTest(hooks)

  test('copy() gives the text of the range of the active cell', async function (assert) {
    const { table } = makeEditTable()
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} /></template>,
    )
    const grid = GridHarness.named(ember(), 'Items')
    await grid.cell(1, 'name').focus()
    const copied = await grid.copy()
    assert.strictEqual(copied.text, 'Item 1')
    assert.true(copied.handled)
    assert.strictEqual(copied.refused, undefined)
    assert.strictEqual(await grid.liveMessage(), '')
    await a11yAuditChecked()
  })

  test('copy() gives the reason of a refusal, and liveMessage() the announcement', async function (assert) {
    const { table } = makeEditTable(5)
    const model = halfLoaded(() => table.getRowModel().rows)
    await render(
      <template>
        <LatticeGrid @table={{table}} @rowModel={{model}} @label="Items" @rowHeight={{32}} />
      </template>,
    )
    const grid = GridHarness.named(ember(), 'Items')
    await grid.cell(4, 'name').focus()
    await grid.press('ArrowDown', { shiftKey: true })
    const copied = await grid.copy()
    assert.strictEqual(copied.refused, 'notLoaded')
    assert.false(copied.handled, 'the grid writes nothing')
    assert.strictEqual(copied.text, '')
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: some rows are not loaded. Copy again when they load.',
    )
    await a11yAuditChecked()
  })
})
