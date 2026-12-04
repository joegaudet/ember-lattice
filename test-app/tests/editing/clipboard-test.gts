// Editing: a copy that cannot be wrong (ADR 0028). A copy is the full text of the ranges, or a
// refusal with a reason: rows that are not loaded, rows that failed, too many cells, or (opt-in)
// ranges that do not share rows or columns. A refusal writes nothing, is announced in the live
// region and goes to `@onCopyRefused`.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, waitUntil } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import type { CopyRefusal, GridRow, GridRowModel } from '@ember-lattice/ember'
import { InfiniteRowModel } from '@ember-lattice/data'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'
import { makeServerCellTable, peopleSource } from 'test-app/data/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const ROW_H = 32

/** Ten rows: the first five are loaded, and the others are not loaded (or failed). */
function halfLoaded(rows: () => ReadonlyArray<GridRow>, options: { failed?: boolean } = {}) {
  const loads: Array<[number, number]> = []
  const model: GridRowModel = {
    rowCount: 10,
    displayCount: 10,
    rowAt: (index: number) => (index < 5 ? rows()[index] : undefined),
    failedAt: (index: number) => options.failed === true && index >= 5,
    setRange: () => {},
    loadRange: (start: number, end: number) => {
      loads.push([start, end])
      return Promise.resolve()
    },
  }
  return { model, loads }
}

const grid = () => GridEditHarness.named(ember(), 'Items')

module('Editing | copy refusal', function (hooks) {
  setupRenderingTest(hooks)

  test('a copy of loaded rows is the same as in 1.0', async function (assert) {
    const { table } = makeEditTable(5)
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} /></template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.extend('ArrowDown')
    await g.extend('ArrowRight')
    const copied = await g.copy()
    assert.true(copied.handled, 'the grid writes the clipboard')
    assert.strictEqual(copied.text, 'Item 0\t10\nItem 1\t20')
    assert.strictEqual(
      copied.html,
      '<table><tr><td>Item 0</td><td>10</td></tr><tr><td>Item 1</td><td>20</td></tr></table>',
    )
    assert.deepEqual(await g.tryCopy(), { text: 'Item 0\t10\nItem 1\t20' })
    assert.strictEqual(await g.liveMessage(), '', 'no message')
    await a11yAuditChecked()
  })

  test('rows that are not loaded: the copy is refused, announced, and the rows load', async function (assert) {
    const { table } = makeEditTable(5)
    const { model, loads } = halfLoaded(() => table.getRowModel().rows)
    const refused: CopyRefusal[] = []
    const onCopyRefused = (reason: CopyRefusal) => refused.push(reason)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @rowModel={{model}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @onCopyRefused={{onCopyRefused}}
        />
      </template>,
    )
    const g = grid()
    await g.cell(3, 'name').focus()
    await g.extend('ArrowDown')
    await g.extend('ArrowDown')
    const copied = await g.copy()
    assert.false(copied.handled, 'the grid writes nothing')
    assert.strictEqual(copied.text, '', 'the clipboard is empty')
    assert.strictEqual(
      await g.liveMessage(),
      'Copy refused: some rows are not loaded. Copy again when they load.',
    )
    assert.deepEqual(refused, ['notLoaded'])
    assert.deepEqual(loads, [[3, 6]], 'the grid asks the row model to load the rows')
    assert.deepEqual(await g.tryCopy(), { refused: 'notLoaded' })
    await a11yAuditChecked()
  })

  test('rows that failed to load: the copy is refused with the failed reason', async function (assert) {
    const { table } = makeEditTable(5)
    const { model, loads } = halfLoaded(() => table.getRowModel().rows, { failed: true })
    await render(
      <template>
        <LatticeGrid @table={{table}} @rowModel={{model}} @label="Items" @rowHeight={{ROW_H}} />
      </template>,
    )
    const g = grid()
    await g.cell(4, 'name').focus()
    await g.extend('ArrowDown')
    assert.deepEqual(await g.tryCopy(), { refused: 'failed' })
    assert.strictEqual(await g.liveMessage(), 'Copy refused: some rows did not load.')
    assert.deepEqual(loads, [], 'a failed row does not load again by itself')
    await a11yAuditChecked()
  })

  test('more cells than @copyLimit: the copy is refused, and a cut clears nothing', async function (assert) {
    const { table, onCellEdit, data } = makeEditTable(5)
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @copyLimit={{4}}
          @editing={{editing}}
        />
      </template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.extend('ArrowDown')
    await g.extend('ArrowDown')
    await g.extend('ArrowRight')
    assert.deepEqual(await g.tryCopy(), { refused: 'tooLarge' })
    assert.strictEqual(await g.liveMessage(), 'Copy refused: the selection has more than 4 cells.')
    const cut = await g.cut()
    assert.false(cut.handled, 'the cut is refused too')
    assert.deepEqual(
      data().map(item => item.name),
      ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4'],
      'no cell is cleared',
    )
    await g.mouseDown(4, 'name')
    await g.cell(4, 'name').focus()
    await g.extend('ArrowUp')
    assert.deepEqual(await g.tryCopy(), { text: 'Item 3\nItem 4' }, 'a small range copies')
    await a11yAuditChecked()
  })

  test('many ranges join as in 1.0, unless @copyManyRanges is refuse', async function (assert) {
    const { table } = makeEditTable(3)
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} /></template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.mouseDown(0, 'name')
    await g.mouseDown(2, 'qty', { ctrlKey: true })
    assert.deepEqual(await g.tryCopy(), { text: 'Item 0\n30' }, 'the ranges join')
    await a11yAuditChecked()
  })

  test('with @copyManyRanges="refuse", ranges that do not share rows or columns are refused', async function (assert) {
    const { table } = makeEditTable(3)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @copyManyRanges="refuse"
        />
      </template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.mouseDown(0, 'name')
    await g.mouseDown(2, 'qty', { ctrlKey: true })
    assert.deepEqual(await g.tryCopy(), { refused: 'manyRanges' })
    assert.strictEqual(
      await g.liveMessage(),
      'Copy refused: the ranges do not share the same rows or the same columns.',
    )
    await g.mouseDown(0, 'name')
    await g.mouseDown(2, 'name', { ctrlKey: true })
    assert.deepEqual(
      await g.tryCopy(),
      { text: 'Item 0\nItem 2' },
      'ranges in the same column copy',
    )
    await a11yAuditChecked()
  })

  test('the locale text replaces the message, also in an RTL grid', async function (assert) {
    const { table } = makeEditTable(5)
    const text = { 'grid.copy.tooLarge': 'Kopie abgelehnt: mehr als {limit} Zellen.' }
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @copyLimit={{2}}
          @localeText={{text}}
          dir="rtl"
        />
      </template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.extend('ArrowLeft')
    assert.deepEqual(
      await g.tryCopy(),
      { text: 'Item 0\t10' },
      'in RTL, ArrowLeft extends to the next column',
    )
    await g.extend('ArrowDown')
    assert.deepEqual(await g.tryCopy(), { refused: 'tooLarge' })
    assert.strictEqual(await g.liveMessage(), 'Kopie abgelehnt: mehr als 2 Zellen.')
    await a11yAuditChecked()
  })

  test('the infinite row model: copy, see the refusal, wait for the load, and copy again', async function (assert) {
    const source = peopleSource(300)
    const table = makeServerCellTable()
    const model = new InfiniteRowModel({ source, table, blockSize: 50, maxBlocks: 2 })
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @rowModel={{model}} @label="People" @rowHeight={{ROW_H}} />
        </div>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    source.resolveAll()
    const people = GridEditHarness.named(ember(), 'People')
    await waitUntil(() => model.rowCount === 300)
    await people.cell(0, 'name').focus()
    await people.press('a', { ctrlKey: true })
    assert.deepEqual(await people.tryCopy(), { refused: 'notLoaded' })
    await waitUntil(() => source.pending.length >= 5, { timeout: 2000 })
    source.resolveAll()
    await waitUntil(() => model.idle)
    const copied = await people.tryCopy()
    assert.true('text' in copied, 'the second copy succeeds')
    const lines = 'text' in copied ? copied.text.split('\n') : []
    assert.strictEqual(lines.length, 300, 'all rows, also the ones out of the cache size')
    assert.strictEqual(lines[299], 'Person 299\tblue\t1299')
    await a11yAuditChecked()
  })
})
