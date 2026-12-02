// Editing: the grid live region announces a save, a failed save and a paste (contract section 9).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { fillIn, find, focus, render, settled, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const live = () => find('.lt-live [data-live="edit"]')!

async function edit(row: number, column: string, text: string) {
  await focus(cell(row, column))
  await triggerKeyEvent(cell(row, column), 'keydown', 'Enter')
  await fillIn('.lt-overlay .lt-editor .fw-control', text)
  await triggerKeyEvent('.lt-overlay .lt-editor .fw-control', 'keydown', 'Enter')
}

module('Editing | announcements', function (hooks) {
  setupRenderingTest(hooks)

  test('a save, a failed save and a paste go to the live region', async function (assert) {
    const { table, onCellEdit } = makeEditTable()
    let fail = false
    const editing = new EditController({
      onCellEdit: (row, columnId, value) =>
        fail ? Promise.reject(new Error('The server is down')) : onCellEdit(row, columnId, value),
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    await edit(0, 'name', 'Bolt')
    assert.dom(live()).hasText('Saved Name')
    fail = true
    await edit(1, 'name', 'Nut')
    assert.dom(live()).hasText('The save of Name failed: The server is down')
    fail = false
    await focus(cell(2, 'name'))
    const data = new DataTransfer()
    data.setData('text/plain', 'A\t5\nB\tx')
    cell(2, 'name').dispatchEvent(
      new ClipboardEvent('paste', { clipboardData: data, bubbles: true, cancelable: true }),
    )
    await settled()
    assert.dom(live()).hasText('Pasted 3 cells. 1 value was refused.')
    await a11yAuditChecked()
  })
})
