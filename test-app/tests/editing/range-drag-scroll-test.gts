// Scroll at the edge during a drag (ADR 0029). A drag of a cell range, of the fill handle or of a
// row to a point outside the view scrolls the grid while the pointer stays there. The range grows
// to the cell at the edge, so it reaches rows that were not rendered when the drag started.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRowMove } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'
import { makeTable } from 'test-app/grid/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const HOLD = 600

/** The 0-based data rows of the range cells. */
const rangeRows = (cells: string[]) => cells.map(cell => Number(cell.split(':')[0]))

module('Editing | scroll at the edge during a drag', function (hooks) {
  setupRenderingTest(hooks)

  test('a range drag under the view scrolls, and the range reaches rows not rendered at the start', async function (assert) {
    const { table } = makeEditTable(300)
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} />
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    const before = await grid.renderedRowIndexes()
    const lastBefore = (before.at(-1) ?? 0) - 2
    const box = await grid.self.boundingBox()
    await grid.dragRange(
      { rowIndex: 2, column: 'name' },
      { x: box.x + 60, y: box.y + box.height + 80 },
      { holdMs: HOLD },
    )
    const rows = rangeRows(await grid.rangeCells())
    const last = Math.max(...rows)
    assert.true(last > lastBefore, `the range reaches row ${last}, past row ${lastBefore}`)
    assert.false(rows.includes(1), 'the range starts at row 2')
    // The active row stays rendered (row recycling holds it), so read the last rendered row.
    const after = await grid.renderedRowIndexes()
    assert.true((after.at(-1) ?? 0) > (before.at(-1) ?? 0), 'the grid scrolled')
    await a11yAuditChecked()
  })

  test('a pointer outside the cells grows the range to the edge cell; no hold, no scroll', async function (assert) {
    const { table } = makeEditTable(300)
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} />
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    const before = await grid.renderedRowIndexes()
    const box = await grid.self.boundingBox()
    await grid.dragRange(
      { rowIndex: 1, column: 'name' },
      { x: box.x + 60, y: box.y + box.height + 80 },
    )
    const rows = rangeRows(await grid.rangeCells())
    assert.true(Math.max(...rows) >= 6, 'the range grows to the last row in view')
    assert.deepEqual(await grid.renderedRowIndexes(), before, 'no scroll without a hold')
    await a11yAuditChecked()
  })

  test('in RTL, a drag past the left edge scrolls to the inline end', async function (assert) {
    const { table } = makeEditTable(50)
    await render(
      <template>
        <div style="block-size: 300px; inline-size: 260px">
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} dir="rtl" />
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    const box = await grid.self.boundingBox()
    await grid.dragRange(
      { rowIndex: 1, column: 'name' },
      { x: box.x - 60, y: box.y + 60 },
      { holdMs: HOLD },
    )
    const columns = new Set((await grid.rangeCells()).map(cell => cell.split(':')[1]))
    assert.true(columns.has('name'), 'the range starts at Name')
    assert.true(
      columns.has('done'),
      `the range reaches the last column: ${[...columns].join(', ')}`,
    )
    await a11yAuditChecked()
  })

  test('a fill handle drag under the view scrolls and fills rows not rendered at the start', async function (assert) {
    const { table, onCellEdit, data } = makeEditTable(300)
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    const lastBefore = ((await grid.renderedRowIndexes()).at(-1) ?? 0) - 2
    await grid.cell(0, 'status').click()
    const box = await grid.self.boundingBox()
    await grid.dragFillTo({ x: box.x + 300, y: box.y + box.height + 80 }, { holdMs: HOLD })
    // The fill writes 'open' (the status of row 0) down: the first row that is not 'open' ends it.
    const lastFilled = data().findIndex(item => item.status !== 'open') - 1
    assert.true(lastFilled > lastBefore, `the fill reaches row ${lastFilled}, past ${lastBefore}`)
    await a11yAuditChecked()
  })

  test('a row drag under the view scrolls, and the drop is at the edge row', async function (assert) {
    const table = makeTable({ rowCount: 300, colCount: 3, lattice: { 0: { rowDrag: true } } })
    const moves: GridRowMove[] = []
    const onMove = (move: GridRowMove) => moves.push(move)
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} @onRowMove={{onMove}} />
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Orders')
    const lastBefore = ((await grid.renderedRowIndexes()).at(-1) ?? 0) - 2
    const box = await grid.self.boundingBox()
    await grid.dragRow(1, { x: box.x + 60, y: box.y + box.height + 80 }, { holdMs: HOLD })
    assert.strictEqual(moves.length, 1, 'one move')
    assert.true((moves[0]?.toIndex ?? 0) > lastBefore, `the drop row ${moves[0]?.toIndex}`)
    await a11yAuditChecked()
  })
})
