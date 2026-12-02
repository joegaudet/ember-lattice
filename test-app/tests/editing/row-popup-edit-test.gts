// Editing: popup edit (the editor under the cell) and full-row edit (one editor for each
// editable column over the row, one undo step).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { fillIn, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const field = (column: string) =>
  `.lt-overlay .lt-row-editor [data-column-id="${column}"] .fw-control`

module('Editing | popup and row edit', function (hooks) {
  setupRenderingTest(hooks)

  test('a popup column opens its editor under the cell', async function (assert) {
    const { table, onCellEdit } = makeEditTable(5, { popup: ['name'] })
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(1, 'name'))
    await triggerKeyEvent(cell(1, 'name'), 'keydown', 'Enter')
    const editor = find('.lt-overlay .lt-editor')!
    assert.dom(editor).hasAttribute('data-lt-edit-mode', 'popup')
    const a = editor.getBoundingClientRect()
    const b = cell(1, 'name').getBoundingClientRect()
    assert.true(Math.abs(a.top - b.bottom) < 1, 'it is under the cell')
    assert.true(Math.abs(a.left - b.left) < 1, 'it starts at the cell')
    await fillIn('.lt-overlay .lt-editor .fw-control', 'Bolt')
    await triggerKeyEvent('.lt-overlay .lt-editor .fw-control', 'keydown', 'Enter')
    assert.dom(cell(1, 'name')).hasText('Bolt')
    await a11yAuditChecked()
  })

  test('row edit: Enter opens all fields; Tab moves between them; Enter saves one undo step', async function (assert) {
    const { table, onCellEdit, data } = makeEditTable()
    const editing = new EditController({ onCellEdit, rowEdit: true })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(0, 'qty'))
    await triggerKeyEvent(cell(0, 'qty'), 'keydown', 'Enter')
    assert.dom('.lt-overlay .lt-row-editor').hasAttribute('role', 'group')
    assert.dom('.lt-overlay .lt-row-editor').hasAria('label', 'Edit row 1')
    assert.strictEqual(
      findAll('.lt-row-editor .lt-row-editor-field').length,
      5,
      'the editable columns',
    )
    assert.dom(field('qty')).isFocused('the field of the cell has the focus')
    assert.dom(field('name')).hasValue('Item 0').hasAria('label', 'Name')
    const a = find('.lt-row-editor')!.getBoundingClientRect()
    const b = cell(0, 'name').getBoundingClientRect()
    assert.true(Math.abs(a.top - b.top) < 1 && Math.abs(a.left - b.left) < 1, 'over the row')
    await fillIn(field('name'), 'Bolt')
    await fillIn(field('qty'), '7')
    await triggerKeyEvent(field('qty'), 'keydown', 'Enter')
    assert.dom('.lt-row-editor').doesNotExist('it closes')
    assert.strictEqual(data()[0]!.name, 'Bolt')
    assert.strictEqual(data()[0]!.qty, 7)
    assert.dom(cell(1, 'qty')).isFocused('the focus moves down')
    await triggerKeyEvent(cell(1, 'qty'), 'keydown', 'Z', { ctrlKey: true })
    assert.strictEqual(data()[0]!.name, 'Item 0', 'one undo restores the row')
    assert.strictEqual(data()[0]!.qty, 10)
    await a11yAuditChecked()
  })

  test('row edit: Escape cancels all fields; a bad value keeps the row open', async function (assert) {
    const { table, onCellEdit, data } = makeEditTable()
    const editing = new EditController({ onCellEdit, rowEdit: true })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    await focus(cell(0, 'name'))
    await triggerKeyEvent(cell(0, 'name'), 'keydown', 'Enter')
    await fillIn(field('name'), 'Bolt')
    await triggerKeyEvent(field('name'), 'keydown', 'Escape')
    assert.dom('.lt-row-editor').doesNotExist()
    assert.strictEqual(data()[0]!.name, 'Item 0', 'nothing is written')
    assert.dom(cell(0, 'name')).isFocused()
    await triggerKeyEvent(cell(0, 'name'), 'keydown', 'Enter')
    await fillIn(field('name'), '')
    await triggerKeyEvent(field('name'), 'keydown', 'Enter')
    assert.dom('.lt-row-editor').exists('a bad value keeps it open')
    assert.dom('.lt-row-editor [role="alert"]').hasText('Name: A name is required')
    await a11yAuditChecked()
  })
})
