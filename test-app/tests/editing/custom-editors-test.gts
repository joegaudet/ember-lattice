// Editing: custom cell editors and cell renderers made of Joinery components (a combobox, a tag
// input with chips, a star rating, a calendar in a popup editor, a badge and a progress bar).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  fillIn,
  find,
  findAll,
  focus,
  render,
  triggerKeyEvent,
  waitUntil,
} from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { GridEditHarness, GridHarness } from '@ember-lattice/test-support'
import { ember } from '@harnessed-ts/ember'
import { EditableTasks, taskId } from 'test-app/editing/joinery-editors'
import TaskColumns from 'test-app/editing/task-columns'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const input = () => find('.lt-overlay .lt-editor input:not([type="hidden"])') as HTMLInputElement

module('Editing | custom editors', function (hooks) {
  setupRenderingTest(hooks)

  test('a combobox editor opens on a single click; Enter picks, then Enter saves', async function (assert) {
    const tasks = new EditableTasks()
    const trigger = { status: 'singleClick' } as const
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} @trigger={{trigger}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(cell(0, 'status')).hasText('To do', 'the renderer shows the value')
    await grid.cell(0, 'status').click()
    await editor.isEditorOpen().should.be.true()
    assert.dom(input()).isFocused('the focus is in the real input').hasAria('label', 'Status')
    assert.true(input().id.endsWith('-editor'), 'the input has the editor ID')
    await editor.typeInEditor('Don')
    await editor.pressInEditor('Enter')
    // The first Enter picks the item.
    await editor.isEditorOpen().should.be.true()
    assert.strictEqual(tasks.rows[0]!.status, 'To do')
    await editor.pressInEditor('Enter')
    // The second Enter saves.
    await editor.isEditorOpen().should.be.false()
    assert.strictEqual(tasks.rows[0]!.status, 'Done')
    assert.dom(cell(0, 'status')).hasText('Done')
    assert.dom(cell(1, 'status')).isFocused('the focus moves down')
    await a11yAuditChecked()
  })

  test('Escape closes the open list first, then cancels the edit', async function (assert) {
    const tasks = new EditableTasks()
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(1, 'status').doubleClick()
    await editor.typeInEditor('D')
    assert.dom('[data-jn-combobox-popup]').exists('the list is open')
    await editor.pressInEditor('Escape')
    assert.dom('[data-jn-combobox-popup]').doesNotExist('the list closes')
    // The edit stays open.
    await editor.isEditorOpen().should.be.true()
    await editor.pressInEditor('Escape')
    // The second Escape cancels.
    await editor.isEditorOpen().should.be.false()
    assert.strictEqual(tasks.rows[1]!.status, 'Doing')
    assert.dom(cell(1, 'status')).isFocused('the focus goes back to the cell')
    await a11yAuditChecked()
  })

  test('a tag input with chips in a popup editor: Backspace removes a chip, Enter saves', async function (assert) {
    const tasks = new EditableTasks()
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(cell(2, 'tags')).hasText('ops design')
    await grid.cell(2, 'tags').doubleClick()
    await editor.editorMode().should.equal('popup')
    assert.dom(input()).isFocused()
    assert.dom('.lt-editor').includesText('design', 'the chips show the tags')
    await editor.pressInEditor('Backspace')
    await editor.pressInEditor('Enter')
    await editor.isEditorOpen().should.be.false()
    assert.deepEqual(tasks.rows[2]!.tags, ['ops'])
    assert.dom(cell(2, 'tags')).hasText('ops')
    await a11yAuditChecked()
  })

  test('a star rating: the focus goes to the checked star; Enter saves the new rating', async function (assert) {
    const tasks = new EditableTasks()
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(1, 'rating').doubleClick()
    // The focus is in the editor.
    await editor.isEditorFocused().should.be.true()
    assert.dom(document.activeElement).isChecked('the checked star has the focus')
    const stars = findAll('.lt-editor input[type="radio"]')
    await click(stars[1]!)
    await editor.pressInEditor('Enter')
    await editor.isEditorOpen().should.be.false()
    assert.strictEqual(tasks.rows[1]!.rating, 2)
    await a11yAuditChecked()
  })

  test('a calendar in a popup editor: it is wider than the cell, and Enter on a day saves it', async function (assert) {
    const tasks = new EditableTasks()
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const grid = GridHarness.named(ember(), 'Tasks')
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(0, 'due').doubleClick()
    await editor.editorMode().should.equal('popup')
    const box = find('.lt-editor')!.getBoundingClientRect()
    const at = cell(0, 'due').getBoundingClientRect()
    assert.true(box.width > at.width, 'the popup is wider than the cell')
    assert.true(Math.abs(box.top - at.bottom) < 1, 'it opens under the cell')
    // The focus is in the calendar.
    await editor.isEditorFocused().should.be.true()
    const day = '.lt-editor button[data-test-jn-value="2026-03-20"]'
    await click(day)
    await focus(day)
    await triggerKeyEvent(day, 'keydown', 'Enter')
    await editor.isEditorOpen().should.be.false()
    assert.strictEqual(tasks.rows[0]!.due, '2026-03-20')
    await a11yAuditChecked()
  })

  test('a renderer shows the optimistic value while the save waits', async function (assert) {
    const tasks = new EditableTasks()
    let release = () => {}
    tasks.holdSaves(new Promise<void>(resolve => (release = resolve)))
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const progress = () => cell(0, 'done').querySelector('[role="progressbar"]')
    assert.dom(progress()).hasAria('valuenow', '0')
    await focus(cell(0, 'done'))
    await triggerKeyEvent(cell(0, 'done'), 'keydown', 'Enter')
    await fillIn(input(), '75')
    const saved = editor.pressInEditor('Enter')
    await waitUntil(() => progress()?.getAttribute('aria-valuenow') === '75')
    assert.dom(progress()).hasAria('valuenow', '75', 'the renderer shows the new value')
    assert.strictEqual(tasks.rows[0]!.done, 0, 'the save waits')
    release()
    await saved
    assert.strictEqual(tasks.rows[0]!.done, 75)
    await a11yAuditChecked()
  })

  test('a popup editor that does not fit under the cell opens over the cell top', async function (assert) {
    const items = new EditableItems(20)
    const popup = ['name']
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    await render(
      <template>
        <div style="block-size: 150px">
          <LatticeGrid
            @data={{items.rows}}
            @getRowId={{itemId}}
            @features={{rangeFeatures}}
            @tableOptions={{keepRanges}}
            @label="Items"
            @rowHeight={{32}}
            @editing={{editing}}
            as |g|
          >
            <ItemColumns @g={{g}} @popup={{popup}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    const view = find('.lt-scroller')!.getBoundingClientRect()
    // The last row that is all in the view: the editor (one row high) does not fit under it.
    let last = 0
    while (cell(last + 1, 'name').getBoundingClientRect().bottom <= view.bottom) last += 1
    await focus(cell(last, 'name'))
    await triggerKeyEvent(cell(last, 'name'), 'keydown', 'Enter')
    const editor = find('.lt-overlay .lt-editor')!.getBoundingClientRect()
    const at = cell(last, 'name').getBoundingClientRect()
    assert.true(editor.bottom <= view.bottom + 1, 'the editor is inside the view')
    assert.true(Math.abs(editor.bottom - at.top) < 1, 'it ends at the top of the cell')
    await a11yAuditChecked()
  })

  test('a click on the content of a renderer (the stars of a rating) opens the editor', async function (assert) {
    const tasks = new EditableTasks()
    const trigger = { rating: 'singleClick' } as const
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    const editor = GridEditHarness.named(ember(), 'Tasks')
    await render(
      <template>
        <LatticeGrid
          @data={{tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label="Tasks"
          @rowHeight={{40}}
          @editing={{editing}}
          as |g|
        >
          <TaskColumns @g={{g}} @trigger={{trigger}} />
        </LatticeGrid>
      </template>,
    )
    const star = cell(0, 'rating').querySelector<HTMLElement>('input, svg, label')
    assert.ok(star, 'the renderer has stars')
    await click(star!)
    // The editor opens.
    await editor.isEditorOpen().should.be.true()
    await editor.isEditorFocused().should.be.true()
    await a11yAuditChecked()
  })

  test('a popup editor that fits neither under nor over the cell moves into the view', async function (assert) {
    const tasks = new EditableTasks()
    const editing = new EditController({ onCellEdit: tasks.onCellEdit })
    await render(
      <template>
        <div style="block-size: 260px">
          <LatticeGrid
            @data={{tasks.rows}}
            @getRowId={{taskId}}
            @features={{rangeFeatures}}
            @label="Tasks"
            @rowHeight={{40}}
            @editing={{editing}}
            as |g|
          >
            <TaskColumns @g={{g}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    await focus(cell(2, 'due'))
    await triggerKeyEvent(cell(2, 'due'), 'keydown', 'Enter')
    const editor = find('.lt-overlay .lt-editor')!.getBoundingClientRect()
    const view = find('.lt-scroller')!.getBoundingClientRect()
    const at = cell(2, 'due').getBoundingClientRect()
    assert.true(at.bottom + editor.height > view.bottom, 'it does not fit under the cell')
    assert.true(at.top - editor.height < view.top, 'it does not fit over the cell')
    assert.true(editor.bottom <= view.bottom + 1, 'its bottom is in the view')
    await a11yAuditChecked()
  })
})
