// Editing: ranges and the clipboard with a `@rowModel` (server rows, contract section 9). The
// grid owns the range. A copy takes the loaded rows; a paste into rows that are not loaded is
// refused, and the live region says so.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, focus, render, settled, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow, GridRowModel } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const key = (target: Element, k: string, shiftKey = false) =>
  triggerKeyEvent(target, 'keydown', k, { shiftKey })

/** Ten rows, and only the first five are loaded. */
function halfLoaded(rows: () => ReadonlyArray<GridRow>): GridRowModel {
  return {
    rowCount: 10,
    displayCount: 10,
    rowAt: (index: number) => (index < 5 ? rows()[index] : undefined),
    setRange: () => {},
  }
}

async function clipboard(type: 'copy' | 'paste', text?: string) {
  const data = new DataTransfer()
  if (text !== undefined) data.setData('text/plain', text)
  const event = new ClipboardEvent(type, { clipboardData: data, bubbles: true, cancelable: true })
  document.activeElement!.dispatchEvent(event)
  await settled()
  return data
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'ArrowDown', true)
    await key(cell(0, 'name'), 'ArrowDown', true)
    await key(cell(0, 'name'), 'ArrowRight', true)
    assert.dom('.lt-grid').hasAria('multiselectable', 'true')
    assert.strictEqual(findAll('.lt-body [aria-selected="true"]').length, 6, 'a 3 by 2 range')
    const copied = await clipboard('copy')
    assert.strictEqual(copied.getData('text/plain'), 'Item 0\t10\nItem 1\t20\nItem 2\t30')

    await key(cell(0, 'name'), 'ArrowDown')
    await key(cell(1, 'name'), 'ArrowDown')
    await key(cell(2, 'name'), 'ArrowDown')
    assert.strictEqual(
      findAll('.lt-body [aria-selected="true"]').length,
      1,
      'a move ends the range',
    )
    await clipboard('paste', 'A\nB\nC')
    assert.dom('.lt-live [data-live="message"]').hasText('Paste refused: some rows are not loaded.')
    assert.deepEqual(
      data().map(item => item.name),
      ['Item 0', 'Item 1', 'Item 2', 'Item 3', 'Item 4'],
      'no value is written',
    )
    await clipboard('paste', 'A\nB')
    assert.deepEqual(
      data().map(item => item.name),
      ['Item 0', 'Item 1', 'Item 2', 'A', 'B'],
      'a paste into loaded rows is written',
    )
    await a11yAuditChecked()
  })
})
