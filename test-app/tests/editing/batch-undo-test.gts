// Editing: batch edit (stage, then commit or discard) and undo and redo (plan section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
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

const ROW_H = 32
install(QUnit)

const grid = () => GridEditHarness.named(ember(), 'Items')

module('Editing | batch and undo', function (hooks) {
  setupRenderingTest(hooks)

  test('a batch edit stages values as dirty cells, then commits all of them', async function (assert) {
    const items = new EditableItems()
    const calls: string[] = []
    const editing = new EditController({
      batch: true,
      onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
        calls.push(`${row.id}/${columnId}=${String(value)}`)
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
    await g.edit(0, 'name', 'First')
    await g.edit(1, 'qty', '99')
    await assert.harness(g.cell(0, 'name')).readsAs('First')
    assert.true(await g.cell(0, 'name').isDirty())
    await assert.harness(g.cell(1, 'qty')).readsAs('99')
    assert.true(await g.cell(1, 'qty').isDirty())
    assert.false(await g.cell(2, 'qty').isDirty())
    assert.strictEqual(editing.dirtyCount, 2)
    assert.deepEqual(calls, [], 'nothing saves before the commit')
    await a11yAuditChecked()

    await editing.commitAll()
    await settled()
    assert.deepEqual(calls, ['i0/name=First', 'i1/qty=99'])
    await assert.harness(g.cell(0, 'name')).readsAs('First')
    assert.false(await g.cell(0, 'name').isDirty())
    assert.strictEqual(editing.dirtyCount, 0)
    await a11yAuditChecked()
  })

  test('a batch edit discards the staged values', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ batch: true, onCellEdit: items.onCellEdit })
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
    await g.edit(0, 'name', 'Gone')
    editing.discard()
    await settled()
    await assert.harness(g.cell(0, 'name')).readsAs('Item 0')
    assert.false(await g.cell(0, 'name').isDirty())
    await a11yAuditChecked()
  })

  test('Ctrl+Z undoes an edit, and Ctrl+Shift+Z and Ctrl+Y redo it', async function (assert) {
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
    await g.edit(0, 'name', 'Changed')
    await assert.harness(g.cell(0, 'name')).readsAs('Changed')
    await g.undo()
    await assert.harness(g.cell(0, 'name')).readsAs('Item 0', 'undo')
    await g.redo({ shift: true })
    await assert.harness(g.cell(0, 'name')).readsAs('Changed', 'Ctrl+Shift+Z redoes')
    await g.undo()
    await g.redo()
    await assert.harness(g.cell(0, 'name')).readsAs('Changed', 'Ctrl+Y redoes')
    await a11yAuditChecked()
  })
})
