// Editing: the clipboard (copy, paste, cut) and the fill handle (plan section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import * as QUnit from 'qunit'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { GridEditHarness } from '@ember-lattice/test-support'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'

install(QUnit)

const ROW_H = 32
const grid = () => GridEditHarness.named(ember(), 'Items')

module('Editing | clipboard and fill', function (hooks) {
  setupRenderingTest(hooks)

  test('a copy puts the range on the clipboard as TSV and HTML', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @editing={{editing}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.extend('ArrowDown')
    await g.extend('ArrowRight')
    const copied = await g.copy()
    assert.true(copied.handled)
    assert.strictEqual(copied.text, 'Item 0\t10\nItem 1\t20')
    assert.strictEqual(
      copied.html,
      '<table><tr><td>Item 0</td><td>10</td></tr><tr><td>Item 1</td><td>20</td></tr></table>',
    )
    await a11yAuditChecked()
  })

  test('a paste parses each value with its column, skips cells with no editor, and is one undo step', async function (assert) {
    const items = new EditableItems()
    const values: unknown[] = []
    const columns: string[] = []
    const editing = new EditController({
      onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
        values.push(value)
        columns.push(columnId)
        return items.onCellEdit(row, columnId, value)
      },
    })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @editing={{editing}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.paste('5\t2026-05-05\n6\t2026-06-06\n', { rowIndex: 1, column: 'qty' })
    await assert.harness(g.cell(1, 'qty')).readsAs('5')
    await assert.harness(g.cell(2, 'qty')).readsAs('6')
    await assert.harness(g.cell(2, 'due')).readsAs('2026-06-06')
    assert.deepEqual(values.slice(0, 2), [5, '2026-05-05'], 'qty parses to a number')
    await g.paste('\tnot a number', { rowIndex: 3, column: 'name' })
    assert.strictEqual(columns.length, 4, 'the schemas refuse an empty name and NaN: no save')
    await assert.harness(g.cell(3, 'name')).readsAs('Item 3')
    await g.paste('x\ty', { rowIndex: 0, column: 'done' })
    assert.deepEqual(columns.slice(4), ['done'], 'the code column has no editor: no save')
    await g.undo()
    await g.undo()
    await assert.harness(g.cell(1, 'qty')).readsAs('20', 'one undo step for the first paste')
    await assert.harness(g.cell(2, 'due')).readsAs('2026-01-03')
    await a11yAuditChecked()
  })

  test('a cut copies and clears the range; undo gives the values back', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @editing={{editing}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.cell(0, 'due').focus()
    await g.extend('ArrowDown')
    const cut = await g.cut()
    assert.strictEqual(cut.text, '2026-01-01\n2026-01-02')
    await assert.harness(g.cell(0, 'due')).readsAs('')
    await assert.harness(g.cell(1, 'due')).readsAs('')
    await g.undo()
    await assert.harness(g.cell(1, 'due')).readsAs('2026-01-02')
    await g.cell(0, 'name').focus()
    await g.cut()
    await assert
      .harness(g.cell(0, 'name'))
      .readsAs('Item 0', 'the name schema refuses an empty name')
    await a11yAuditChecked()
  })

  test('the fill handle extends a series down, as one undo step', async function (assert) {
    const items = new EditableItems(6)
    items.write('i0', 'qty', 5)
    items.write('i1', 'qty', 7)
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @editing={{editing}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.cell(0, 'qty').focus()
    await g.extend('ArrowDown')
    assert.deepEqual(
      await g.fillHandle(),
      { rowIndex: 1, column: 'qty', hidden: true },
      'one fill handle, at the end of the range, hidden from the reader',
    )
    await g.dragFill(4, 'qty')
    const filled = []
    for (const r of [2, 3, 4, 5]) filled.push(await g.cell(r, 'qty').text())
    assert.deepEqual(filled, ['9', '11', '13', '60'])
    assert.true(await g.cell(4, 'qty').isInRange(), 'the range grows')
    await g.undo()
    await assert.harness(g.cell(4, 'qty')).readsAs('50', 'undo')
    await a11yAuditChecked()
  })

  test('the fill handle repeats text with no number, and extends text with a number', async function (assert) {
    const items = new EditableItems(4)
    items.write('i0', 'name', 'Box 7')
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @editing={{editing}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.cell(0, 'name').focus()
    await g.extend('ArrowRight')
    await g.extend('ArrowRight')
    await g.extend('ArrowRight')
    await g.dragFill(2, 'status')
    await assert.harness(g.cell(1, 'name')).readsAs('Box 8')
    await assert.harness(g.cell(2, 'name')).readsAs('Box 9')
    await assert.harness(g.cell(2, 'status')).readsAs('open', 'a copy of the text')
    await assert.harness(g.cell(1, 'status')).readsAs('open')
    await a11yAuditChecked()
  })

  test('Ctrl+D fills down and Cmd+R fills right over the range, each as one undo step', async function (assert) {
    const items = new EditableItems(4)
    items.write('i0', 'qty', 5)
    items.write('i0', 'name', 7)
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{ROW_H}}
          @editing={{editing}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.cell(0, 'qty').focus()
    await g.extend('ArrowDown')
    await g.extend('ArrowDown')
    await g.fillDown()
    const qty = async () => [0, 1, 2, 3].map(async r => g.cell(r, 'qty').text())
    assert.deepEqual(
      await Promise.all(await qty()),
      ['5', '5', '5', '40'],
      'the top row fills the range',
    )
    await g.undo()
    assert.deepEqual(await Promise.all(await qty()), ['5', '20', '30', '40'], 'one undo step')

    // One cell: the source is the cell to the inline start (spreadsheet Ctrl+R).
    await g.cell(0, 'qty').click()
    await g.fillRight({ metaKey: true })
    await assert.harness(g.cell(0, 'qty')).readsAs('7', 'Cmd+R takes the value at the inline start')
    await g.undo()
    await assert.harness(g.cell(0, 'qty')).readsAs('5')
    await a11yAuditChecked()
  })
})
