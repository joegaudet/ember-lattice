// GridHarness.dragRange, GridHarness.dragRow and GridEditHarness.dragFillTo on a real
// LatticeGrid (ADR 0029): a drag to a cell, and a drag to a point under the grid with a hold.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRowMove } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { GridEditHarness, GridHarness } from '@ember-lattice/test-support'
import { makeEditTable } from 'test-app/editing/fixtures'
import { makeTable } from 'test-app/grid/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

install(QUnit)

module('Test support | GridHarness drags', function (hooks) {
  setupRenderingTest(hooks)

  test('dragRange() to a cell makes the range', async function (assert) {
    const { table } = makeEditTable()
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} /></template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.dragRange({ rowIndex: 0, column: 'name' }, { rowIndex: 1, column: 'qty' })
    assert.deepEqual(await grid.rangeCells(), ['0:name', '0:qty', '1:name', '1:qty'])
    await a11yAuditChecked()
  })

  test('dragRange() to a point under the grid, with a hold, scrolls the grid', async function (assert) {
    const { table } = makeEditTable(200)
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} />
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    const box = await grid.self.boundingBox()
    await grid.dragRange(
      { rowIndex: 1, column: 'name' },
      { x: box.x + 40, y: box.y + box.height + 60 },
      { holdMs: 400 },
    )
    const rows = await grid.renderedRowIndexes()
    assert.true(
      (rows.at(-1) ?? 0) > 20,
      `the grid scrolled: the last rendered row is ${rows.at(-1)}`,
    )
    await a11yAuditChecked()
  })

  test('dragRow() moves a row to a cell, and dragFillTo() drops the fill handle', async function (assert) {
    const table = makeTable({ rowCount: 10, colCount: 3, lattice: { 0: { rowDrag: true } } })
    const moves: GridRowMove[] = []
    const onMove = (move: GridRowMove) => moves.push(move)
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} @onRowMove={{onMove}} />
      </template>,
    )
    const grid = GridHarness.named(ember(), 'Orders')
    await grid.dragRow(1, { rowIndex: 4, column: 'c1' })
    assert.deepEqual(
      moves.map(m => [m.fromIndex, m.toIndex]),
      [[1, 4]],
    )
    await a11yAuditChecked()
  })

  test('dragFillTo() drops the fill handle at a point', async function (assert) {
    const { table, onCellEdit, data } = makeEditTable()
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'qty').click()
    const target = await grid.cell(2, 'qty').self.boundingBox()
    await grid.dragFillTo({ x: target.x + 5, y: target.y + target.height / 2 })
    const qty = data().map(item => item.qty)
    assert.notStrictEqual(qty[2], 30, 'row 2 is filled')
    assert.deepEqual(qty.slice(3), [40, 50], 'the rows under the drop do not change')
    await a11yAuditChecked()
  })
})
