// Editing: the clipboard (copy, paste, cut) and the fill handle (plan section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, focus, render, settled, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

const ROW_H = 32
const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
type Mods = { ctrlKey?: boolean; shiftKey?: boolean }
const key = (target: Element, k: string, mods: Mods = {}) =>
  triggerKeyEvent(target, 'keydown', k, mods)

/** Sends a clipboard event to the focused cell, as the browser does on Ctrl+C, X or V. */
async function clipboard(type: 'copy' | 'cut' | 'paste', text?: string) {
  const data = new DataTransfer()
  if (text !== undefined) data.setData('text/plain', text)
  const event = new ClipboardEvent(type, { clipboardData: data, bubbles: true, cancelable: true })
  document.activeElement!.dispatchEvent(event)
  await settled()
  return { data, event }
}

/** Drags the fill handle to the center of a cell. */
async function dragFill(to: Element) {
  const handle = find('.lt-fill-handle')!
  const from = handle.getBoundingClientRect()
  const box = to.getBoundingClientRect()
  const init = { bubbles: true, cancelable: true, pointerId: 1, button: 0, isPrimary: true }
  const at = { clientX: box.left + box.width / 2, clientY: box.top + box.height / 2 }
  handle.dispatchEvent(
    new PointerEvent('pointerdown', { ...init, clientX: from.left, clientY: from.top }),
  )
  handle.dispatchEvent(new PointerEvent('pointermove', { ...init, ...at }))
  handle.dispatchEvent(new PointerEvent('pointerup', { ...init, ...at }))
  await settled()
}

module('Editing | clipboard and fill', function (hooks) {
  setupRenderingTest(hooks)

  test('a copy puts the range on the clipboard as TSV and HTML', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'ArrowDown', { shiftKey: true })
    await key(cell(0, 'name'), 'ArrowRight', { shiftKey: true })
    const { data, event } = await clipboard('copy')
    assert.true(event.defaultPrevented)
    assert.strictEqual(data.getData('text/plain'), 'Item 0\t10\nItem 1\t20')
    assert.strictEqual(
      data.getData('text/html'),
      '<table><tr><td>Item 0</td><td>10</td></tr><tr><td>Item 1</td><td>20</td></tr></table>',
    )
    await a11yAuditChecked()
  })

  test('a paste parses each value with its column, skips cells with no editor, and is one undo step', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const values: unknown[] = []
    const columns: string[] = []
    const editing = new EditController({
      onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
        values.push(value)
        columns.push(columnId)
        return onCellEdit(row, columnId, value)
      },
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(1, 'qty'))
    await clipboard('paste', '5\t2026-05-05\n6\t2026-06-06\n')
    assert.dom(cell(1, 'qty')).hasText('5')
    assert.dom(cell(2, 'qty')).hasText('6')
    assert.dom(cell(2, 'due')).hasText('2026-06-06')
    assert.deepEqual(values.slice(0, 2), [5, '2026-05-05'], 'qty parses to a number')
    await focus(cell(3, 'name'))
    await clipboard('paste', '\tnot a number')
    assert.strictEqual(columns.length, 4, 'the schemas refuse an empty name and NaN: no save')
    assert.dom(cell(3, 'name')).hasText('Item 3')
    await focus(cell(0, 'done'))
    await clipboard('paste', 'x\ty')
    assert.deepEqual(columns.slice(4), ['done'], 'the code column has no editor: no save')
    await key(cell(0, 'done'), 'Z', { ctrlKey: true })
    await key(cell(0, 'done'), 'Z', { ctrlKey: true })
    assert.dom(cell(1, 'qty')).hasText('20', 'one undo step for the first paste')
    assert.dom(cell(2, 'due')).hasText('2026-01-03')
    await a11yAuditChecked()
  })

  test('a cut copies and clears the range; undo gives the values back', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(0, 'due'))
    await key(cell(0, 'due'), 'ArrowDown', { shiftKey: true })
    const { data } = await clipboard('cut')
    assert.strictEqual(data.getData('text/plain'), '2026-01-01\n2026-01-02')
    assert.dom(cell(0, 'due')).hasText('')
    assert.dom(cell(1, 'due')).hasText('')
    await key(cell(0, 'due'), 'Z', { ctrlKey: true })
    assert.dom(cell(1, 'due')).hasText('2026-01-02')
    await focus(cell(0, 'name'))
    await clipboard('cut')
    assert.dom(cell(0, 'name')).hasText('Item 0', 'the name schema refuses an empty name')
    await a11yAuditChecked()
  })

  test('the fill handle extends a series down, as one undo step', async function (assert) {
    const { table, onCellEdit, write } = makeEditTable(6)
    write('i0', 'qty', 5)
    write('i1', 'qty', 7)
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(0, 'qty'))
    await key(cell(0, 'qty'), 'ArrowDown', { shiftKey: true })
    assert.dom('.lt-fill-handle').exists({ count: 1 })
    assert.dom(cell(1, 'qty').querySelector('.lt-fill-handle')).hasAttribute('aria-hidden', 'true')
    await dragFill(cell(4, 'qty'))
    assert.deepEqual(
      [2, 3, 4, 5].map(r => cell(r, 'qty').textContent?.trim()),
      ['9', '11', '13', '60'],
    )
    assert.dom(cell(4, 'qty')).hasAttribute('aria-selected', 'true', 'the range grows')
    await key(cell(0, 'qty'), 'Z', { ctrlKey: true })
    assert.dom(cell(4, 'qty')).hasText('50', 'undo')
    await a11yAuditChecked()
  })

  test('the fill handle repeats text with no number, and extends text with a number', async function (assert) {
    const { table, onCellEdit, write } = makeEditTable(4)
    write('i0', 'name', 'Box 7')
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'ArrowRight', { shiftKey: true })
    await key(cell(0, 'name'), 'ArrowRight', { shiftKey: true })
    await key(cell(0, 'name'), 'ArrowRight', { shiftKey: true })
    await dragFill(cell(2, 'status'))
    assert.dom(cell(1, 'name')).hasText('Box 8')
    assert.dom(cell(2, 'name')).hasText('Box 9')
    assert.dom(cell(2, 'status')).hasText('open', 'a copy of the text')
    assert.dom(cell(1, 'status')).hasText('open')
    await a11yAuditChecked()
  })
})
