// Editing: a copy that cannot be wrong (ADR 0028). Ctrl+C and the menu Copy use one plan. A copy
// is complete, or it is refused with a reason: rows that are not loaded, rows that failed, too
// many cells, or (opt-in) ranges that do not share rows or columns. A refusal writes nothing,
// announces the reason and calls @onCopyRefused.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, waitUntil } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import { setLatticeLocale } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import type { CopyRefusal, GridContextMenuApi, GridRow, GridRowModel } from '@ember-lattice/ember'
import { InfiniteRowModel } from '@ember-lattice/data'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'
import { makeServerRangeTable, peopleSource } from 'test-app/data/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

/** Ten rows: the first five are loaded, and the load of rows 7 to 9 failed. */
function partModel(rows: () => ReadonlyArray<GridRow>): GridRowModel & { loads: number[][] } {
  const loads: number[][] = []
  return {
    loads,
    rowCount: 10,
    displayCount: 10,
    rowAt: (index: number) => (index < 5 ? rows()[index] : undefined),
    failedAt: (index: number) => index >= 7,
    setRange: () => {},
    loadRange: (start: number, end: number) => {
      loads.push([start, end])
      return Promise.resolve()
    },
  }
}

module('Editing | a copy that cannot be wrong', function (hooks) {
  setupRenderingTest(hooks)

  test('a copy of loaded rows is the same as in 1.0, also with many ranges', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const editing = new EditController({ onCellEdit })
    const refusals: CopyRefusal[] = []
    const onCopyRefused = (reason: CopyRefusal) => refusals.push(reason)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @onCopyRefused={{onCopyRefused}}
        />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    await grid.extend('ArrowDown')
    await grid.extend('ArrowRight')
    const one = await grid.copy()
    assert.strictEqual(one.text, 'Item 0\t10\nItem 1\t20')
    assert.true(one.html.startsWith('<table>'), 'the HTML table too')
    assert.strictEqual(one.refused, undefined)

    // A second range that shares no rows and no columns: 1.0 joins the ranges.
    await grid.mouseDown(3, 'due', { ctrlKey: true })
    const two = await grid.copy()
    assert.strictEqual(two.text, 'Item 0\t10\nItem 1\t20\n2026-01-04')
    assert.deepEqual(refusals, [], 'no refusal')
    await a11yAuditChecked()
  })

  test('manyRanges: with @refuseManyRanges, ranges that share no rows or columns are refused', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const editing = new EditController({ onCellEdit })
    const refusals: CopyRefusal[] = []
    const onCopyRefused = (reason: CopyRefusal) => refusals.push(reason)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @refuseManyRanges={{true}}
          @onCopyRefused={{onCopyRefused}}
        />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    await grid.extend('ArrowRight')
    // The same rows, another column: the copy is allowed.
    await grid.mouseDown(0, 'due', { ctrlKey: true })
    const shared = await grid.copy()
    assert.strictEqual(shared.refused, undefined, 'the ranges share the rows')
    assert.true(shared.text.startsWith('Item 0\t10'), shared.text)

    await grid.mouseDown(3, 'qty', { ctrlKey: true })
    const copied = await grid.copy()
    assert.strictEqual(copied.refused, 'manyRanges')
    assert.false(copied.handled, 'nothing is written')
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: the ranges do not share the same rows or the same columns.',
    )
    assert.deepEqual(refusals, ['manyRanges'])
    await a11yAuditChecked()
  })

  test('tooLarge: a range with more cells than @copyLimit is refused', async function (assert) {
    const { table } = makeEditTable()
    const refusals: CopyRefusal[] = []
    const onCopyRefused = (reason: CopyRefusal) => refusals.push(reason)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Items"
          @rowHeight={{32}}
          @copyLimit={{4}}
          @onCopyRefused={{onCopyRefused}}
        />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    await grid.extend('ArrowDown')
    await grid.extend('ArrowRight')
    assert.strictEqual((await grid.copy()).text, 'Item 0\t10\nItem 1\t20', '4 cells: allowed')
    await grid.extend('ArrowDown')
    const copied = await grid.copy()
    assert.strictEqual(copied.refused, 'tooLarge')
    assert.strictEqual(copied.text, '')
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: the selection has more than 4 cells.',
    )
    assert.deepEqual(refusals, ['tooLarge'])
    await a11yAuditChecked()
  })

  test('failed and notLoaded: rows that failed or are not loaded refuse the copy and load', async function (assert) {
    const { table } = makeEditTable(5)
    const model = partModel(() => table.getRowModel().rows)
    const refusals: CopyRefusal[] = []
    const onCopyRefused = (reason: CopyRefusal) => refusals.push(reason)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @rowModel={{model}}
          @label="Items"
          @rowHeight={{32}}
          @onCopyRefused={{onCopyRefused}}
        />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(3, 'name').focus()
    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    const notLoaded = await grid.copy()
    assert.strictEqual(notLoaded.refused, 'notLoaded')
    assert.deepEqual(model.loads, [[3, 6]], 'the grid asks the model to load the range')

    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    const failed = await grid.copy()
    assert.strictEqual(failed.refused, 'failed', 'a failed row comes before a row not loaded')
    assert.strictEqual(await grid.liveMessage(), 'Copy refused: some rows did not load.')
    assert.deepEqual(refusals, ['notLoaded', 'failed'])
    assert.strictEqual(model.loads.length, 1, 'a failed row does not ask for a load')
    await a11yAuditChecked()
  })

  test('an infinite model with a slow source: copy, refusal, load, then copy again', async function (assert) {
    const source = peopleSource(200)
    const table = makeServerRangeTable()
    const model = new InfiniteRowModel({ source, table, blockSize: 50, maxBlocks: 10 })
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @rowModel={{model}} @label="People" @rowHeight={{32}} />
        </div>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    source.resolveAll()
    const grid = GridEditHarness.named(ember(), 'People')
    await waitUntil(async () => (await grid.rowCount()) === 200)
    await grid.cell(0, 'name').focus()
    await grid.press('a', { ctrlKey: true })
    const first = await grid.copy()
    assert.strictEqual(first.refused, 'notLoaded')
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: some rows are not loaded. Copy again when they load.',
    )
    await waitUntil(() => source.pending.length >= 3)
    assert.deepEqual(
      source.pending.map(p => p.request.range),
      [
        { start: 50, end: 100 },
        { start: 100, end: 150 },
        { start: 150, end: 200 },
      ],
      'the rows of the range load',
    )
    source.resolveAll()
    await waitUntil(() => model.idle && model.rowAt(199) !== undefined)
    const second = await grid.copy()
    assert.strictEqual(second.refused, undefined)
    const lines = second.text.split('\n')
    assert.strictEqual(lines.length, 200)
    assert.strictEqual(lines[199], 'Person 199\tgreen\t1199')
    await a11yAuditChecked()
  })

  test('the menu: copyText keeps its 1.0 type, and tryCopyText gives the refusal', async function (assert) {
    const { table } = makeEditTable(5)
    const model = partModel(() => table.getRowModel().rows)
    let api: GridContextMenuApi | undefined
    const keep = (menu: GridContextMenuApi) => {
      api = menu
      return ''
    }
    await render(
      <template>
        <LatticeGrid @table={{table}} @rowModel={{model}} @label="Items" @rowHeight={{32}}>
          <:contextMenu as |menu|>{{keep menu}}</:contextMenu>
        </LatticeGrid>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    await grid.press('F10', { shiftKey: true })
    assert.ok(api, 'the menu block renders')
    assert.deepEqual(api!.tryCopyText(), { text: 'Item 0' })
    assert.strictEqual(api!.copyText(), 'Item 0', 'copyText gives a string')
    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    assert.deepEqual(api!.tryCopyText(true), { refused: 'notLoaded' })
    assert.strictEqual(api!.copyText(), '', 'a refused copyText gives no text')
    await a11yAuditChecked()
  })

  test('the owner locale text replaces the refusal message, also in RTL', async function (assert) {
    setLatticeLocale(this.owner, {
      text: { 'grid.copy.tooLarge': 'Kopieren abgelehnt: mehr als {limit} Zellen.' },
    })
    const { table } = makeEditTable()
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @copyLimit={{1}} dir="rtl" />
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    // In RTL, ArrowLeft goes to the inline end: the range grows to Qty.
    await grid.extend('ArrowLeft')
    assert.strictEqual((await grid.rangeCells()).length, 2)
    const copied = await grid.copy()
    assert.strictEqual(copied.refused, 'tooLarge')
    assert.strictEqual(await grid.liveMessage(), 'Kopieren abgelehnt: mehr als 1 Zellen.')
    await a11yAuditChecked()
  })
})
