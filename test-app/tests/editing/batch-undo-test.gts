// Editing: batch edit (stage, then commit or discard) and undo and redo (plan section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { fillIn, find, focus, render, settled, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

const ROW_H = 32
const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const control = () => find('.lt-overlay .lt-editor .fw-control')!
type Mods = { ctrlKey?: boolean; shiftKey?: boolean }
const key = (target: Element, k: string, mods: Mods = {}) =>
  triggerKeyEvent(target, 'keydown', k, mods)

/** Opens the editor on a cell, types a value and presses Enter. */
async function edit(row: number, column: string, value: string) {
  await focus(cell(row, column))
  await key(cell(row, column), 'Enter')
  await fillIn(control(), value)
  await key(control(), 'Enter')
}

module('Editing | batch and undo', function (hooks) {
  setupRenderingTest(hooks)

  test('a batch edit stages values as dirty cells, then commits all of them', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const calls: string[] = []
    const editing = new EditController({
      batch: true,
      onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
        calls.push(`${row.id}/${columnId}=${String(value)}`)
        return onCellEdit(row, columnId, value)
      },
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await edit(0, 'name', 'First')
    await edit(1, 'qty', '99')
    assert.dom(cell(0, 'name')).hasText('First').hasAttribute('data-dirty')
    assert.dom(cell(1, 'qty')).hasText('99').hasAttribute('data-dirty')
    assert.dom(cell(2, 'qty')).doesNotHaveAttribute('data-dirty')
    assert.strictEqual(editing.dirtyCount, 2)
    assert.deepEqual(calls, [], 'nothing saves before the commit')
    await a11yAuditChecked()

    await editing.commitAll()
    await settled()
    assert.deepEqual(calls, ['i0/name=First', 'i1/qty=99'])
    assert.dom(cell(0, 'name')).hasText('First').doesNotHaveAttribute('data-dirty')
    assert.strictEqual(editing.dirtyCount, 0)
  })

  test('a batch edit discards the staged values', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const editing = new EditController({ batch: true, onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await edit(0, 'name', 'Gone')
    editing.discard()
    await settled()
    assert.dom(cell(0, 'name')).hasText('Item 0').doesNotHaveAttribute('data-dirty')
    await a11yAuditChecked()
  })

  test('Ctrl+Z undoes an edit, and Ctrl+Shift+Z and Ctrl+Y redo it', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await edit(0, 'name', 'Changed')
    assert.dom(cell(0, 'name')).hasText('Changed')
    await key(cell(1, 'name'), 'Z', { ctrlKey: true })
    assert.dom(cell(0, 'name')).hasText('Item 0', 'undo')
    await key(cell(1, 'name'), 'Z', { ctrlKey: true, shiftKey: true })
    assert.dom(cell(0, 'name')).hasText('Changed', 'Ctrl+Shift+Z redoes')
    await key(cell(1, 'name'), 'Z', { ctrlKey: true })
    await key(cell(1, 'name'), 'Y', { ctrlKey: true })
    assert.dom(cell(0, 'name')).hasText('Changed', 'Ctrl+Y redoes')
    await a11yAuditChecked()
  })
})
