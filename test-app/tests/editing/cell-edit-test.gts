// Editing: cell edit through the grid keys, Formwright controls in `.lt-overlay` (plan section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  fillIn,
  find,
  findAll,
  focus,
  render,
  settled,
  triggerEvent,
  triggerKeyEvent,
} from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'

const ROW_H = 32
/** The body cell at a 0-based data row and a column ID. */
const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const editor = () => find('.lt-overlay .lt-editor')
const control = () => find('.lt-overlay .lt-editor .fw-control') as HTMLInputElement | null
const key = (target: Element, k: string, mods: { ctrlKey?: boolean; shiftKey?: boolean } = {}) =>
  triggerKeyEvent(target, 'keydown', k, mods)

module('Editing | cell edit', function (hooks) {
  setupRenderingTest(hooks)

  test('Enter opens a Formwright editor in the overlay; Enter commits, saves and moves down', async function (assert) {
    const items = new EditableItems()
    const calls: string[] = []
    const editing = new EditController({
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    assert.dom('.lt-overlay .lt-editor').exists('the editor is open')
    assert.notOk(editor()!.closest('[role="grid"]'), 'the editor is outside role=grid')
    assert.dom(control()!).hasValue('Item 0')
    assert.dom(control()!).isFocused('the control has focus')
    assert.dom(control()!).hasAttribute('aria-label', 'Name')
    assert
      .dom(cell(0, 'name'))
      .hasAttribute('aria-selected', 'true', 'the cell keeps aria-selected')
    const a = editor()!.getBoundingClientRect()
    const b = cell(0, 'name').getBoundingClientRect()
    assert.true(Math.abs(a.top - b.top) < 1 && Math.abs(a.left - b.left) < 1, 'it is on the cell')
    await a11yAuditChecked()

    await fillIn(control()!, 'Renamed')
    await key(control()!, 'Enter')
    assert.dom('.lt-overlay .lt-editor').doesNotExist('the editor closes')
    assert.deepEqual(calls, ['i0/name=Renamed'])
    assert.dom(cell(0, 'name')).hasText('Renamed')
    assert.dom(cell(1, 'name')).isFocused('focus moves down to the next cell')
    await a11yAuditChecked()
  })

  test('F2 opens the editor, and Escape cancels and gives focus back to the cell', async function (assert) {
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
    await focus(cell(1, 'qty'))
    await key(cell(1, 'qty'), 'F2')
    assert.dom(control()!).hasAttribute('type', 'number')
    await fillIn(control()!, '7')
    await key(control()!, 'Escape')
    assert.dom('.lt-overlay .lt-editor').doesNotExist()
    assert.dom(cell(1, 'qty')).hasText('20', 'the value did not change')
    assert.dom(cell(1, 'qty')).isFocused()
    await a11yAuditChecked()
  })

  test('a typed key starts the edit and replaces the value; Tab commits and moves right', async function (assert) {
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
    await focus(cell(2, 'qty'))
    await key(cell(2, 'qty'), '5')
    assert.dom(control()!).hasValue('5', 'the key replaces the value')
    await key(control()!, 'Tab')
    assert.dom(cell(2, 'qty')).hasText('5')
    assert.dom(cell(2, 'due')).isFocused('Tab moves right')
    await key(cell(2, 'due'), 'Enter')
    assert.dom(control()!).hasAttribute('type', 'date')
    await key(control()!, 'Tab', { shiftKey: true })
    assert.dom(cell(2, 'qty')).isFocused('Shift+Tab moves left')
    await a11yAuditChecked()
  })

  test('the column schema validates: an invalid value keeps the editor open with the error', async function (assert) {
    const items = new EditableItems()
    let saves = 0
    const editing = new EditController({
      onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
        saves++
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    await fillIn(control()!, '  ')
    await key(control()!, 'Enter')
    assert.dom('.lt-overlay .lt-editor').exists('the editor stays open')
    assert.dom('.lt-overlay .lt-editor').hasAttribute('data-lt-edit-state', 'editing')
    assert.dom(control()!).hasAttribute('aria-invalid', 'true')
    assert.dom('.lt-overlay [role="alert"]').hasText('A name is required')
    assert.strictEqual(saves, 0, 'no save')
    await a11yAuditChecked()
    await key(control()!, 'Escape')
    assert.dom(cell(0, 'name')).hasText('Item 0')
  })

  test('the save is optimistic, and a rejected save rolls the value back', async function (assert) {
    const items = new EditableItems()
    let reject: (reason: Error) => void = () => {}
    const editing = new EditController({
      onCellEdit: () =>
        new Promise<void>((_, no) => {
          reject = no
        }),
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    await fillIn(control()!, 'Optimistic')
    await key(control()!, 'Enter')
    assert.dom(cell(0, 'name')).hasText('Optimistic', 'the new value shows before the save ends')
    reject(new Error('no'))
    await settled()
    assert.dom(cell(0, 'name')).hasText('Item 0', 'the value rolls back')
    assert.strictEqual(editing.lastError, 'no')
    await a11yAuditChecked()
  })

  test('select and checkbox columns use the Formwright select and checkbox controls', async function (assert) {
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
    await focus(cell(0, 'status'))
    await key(cell(0, 'status'), 'Enter')
    assert.dom('.lt-overlay select.fw-control').exists()
    assert.deepEqual(
      findAll('.lt-overlay option').map(o => o.textContent?.trim()),
      ['', 'open', 'held', 'closed'],
    )
    await fillIn(control()!, 'held')
    await key(control()!, 'Enter')
    assert.dom(cell(0, 'status')).hasText('held')
    await focus(cell(0, 'done'))
    await key(cell(0, 'done'), 'Enter')
    assert.dom('.lt-overlay input[type="checkbox"]').isChecked()
    await a11yAuditChecked()
    await key(control()!, 'Escape')
    await key(cell(0, 'code'), 'Enter')
    assert.dom('.lt-overlay .lt-editor').doesNotExist('a column with no editor does not edit')
  })

  test('a press on another cell commits the edit; an invalid edit stays on its own cell', async function (assert) {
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    await fillIn(control()!, 'Pressed away')
    await triggerEvent(cell(2, 'qty'), 'mousedown', { button: 0 })
    await focus(cell(2, 'qty'))
    assert.dom('.lt-overlay .lt-editor').doesNotExist('the press commits')
    assert.dom(cell(0, 'name')).hasText('Pressed away')

    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    await fillIn(control()!, '')
    await triggerEvent(cell(2, 'qty'), 'mousedown', { button: 0 })
    await focus(cell(2, 'qty'))
    assert.dom('.lt-overlay .lt-editor').exists('an invalid value keeps the editor open')
    const a = editor()!.getBoundingClientRect()
    const b = cell(0, 'name').getBoundingClientRect()
    assert.true(Math.abs(a.top - b.top) < 1 && Math.abs(a.left - b.left) < 1, 'on its own cell')
    await key(control()!, 'Escape')
    assert.dom(cell(0, 'name')).isFocused('Escape gives focus back to the edited cell')
    await a11yAuditChecked()
  })

  test('a rejected save leaves no undo step', async function (assert) {
    const items = new EditableItems()
    let saves = 0
    const editing = new EditController({
      onCellEdit: () => {
        saves++
        return Promise.reject(new Error('down'))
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    await fillIn(control()!, 'Lost')
    await key(control()!, 'Enter')
    await settled()
    await key(cell(1, 'name'), 'Z', { ctrlKey: true })
    assert.strictEqual(saves, 1, 'Ctrl+Z writes nothing')
    assert.dom(cell(0, 'name')).hasText('Item 0')
    await a11yAuditChecked()
  })

  test('with a mutate function, the save sends update ops, and an error result rolls back', async function (assert) {
    const items = new EditableItems()
    const ops: unknown[] = []
    const editing = new EditController({
      mutate: batch => {
        ops.push(...batch)
        const op = batch[0]!
        if (op.changes['name'] === 'bad') {
          return Promise.resolve({ results: [{ status: 'error' as const, message: 'refused' }] })
        }
        for (const [columnId, value] of Object.entries(op.changes))
          items.write(op.id, columnId, value)
        return Promise.resolve({ results: [{ status: 'ok' as const, id: op.id }] })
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
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    await fillIn(control()!, 'good')
    await key(control()!, 'Enter')
    await settled()
    assert.deepEqual(ops, [{ type: 'update', id: 'i0', changes: { name: 'good' } }])
    assert.dom(cell(0, 'name')).hasText('good')
    await key(cell(1, 'name'), 'Enter')
    await fillIn(control()!, 'bad')
    await key(control()!, 'Enter')
    await settled()
    assert.dom(cell(1, 'name')).hasText('Item 1', 'the error result rolls back')
    assert.strictEqual(editing.lastError, 'refused')
    await a11yAuditChecked()
  })
})
