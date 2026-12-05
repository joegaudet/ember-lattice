// Editing: the pointer triggers of the cell editor (AG Grid `singleClickEdit`,
// `suppressClickEdit`) and the save when the focus leaves the editor
// (`stopEditingWhenCellsLoseFocus`).
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { install } from '@harnessed-ts/qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  doubleClick,
  fillIn,
  find,
  focus,
  render,
  settled,
  triggerKeyEvent,
} from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { GridEditHarness, GridHarness } from '@ember-lattice/test-support'
import { ember } from '@harnessed-ts/ember'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'
import SaleColumns from 'test-app/grid/sale-columns'
import { SALES, rowFeatures, saleId } from 'test-app/grid/row-fixtures'

install(QUnit)

const control = '.lt-overlay .lt-editor .fw-control'
const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!

module('Editing | edit triggers', function (hooks) {
  setupRenderingTest(hooks)

  test('by default a double click opens the editor; a single click does not', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const activated: string[] = []
    const activate = ({ column }: { column: { id: string } }) => activated.push(column.id)
    const grid = GridHarness.named(ember(), 'Items')
    const editor = GridEditHarness.named(ember(), 'Items')
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @onCellActivate={{activate}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(1, 'name').click()
    assert.false(await editor.isEditorOpen(), 'a single click selects only')
    await grid.cell(1, 'name').doubleClick()
    assert.true(await editor.isEditorOpen(), 'a double click opens the editor')
    assert.true(await editor.isEditorFocused(), 'the focus is in the control')
    assert.dom(control).hasValue('Item 1')
    assert.deepEqual(activated, [], 'an edit is not an activation')
    await editor.pressInEditor('Escape')
    // The Code column is at the inline end: scroll it into the view.
    find('.lt-scroller')!.scrollLeft = 2000
    await new Promise(resolve => requestAnimationFrame(resolve))
    await settled()
    await grid.cell(1, 'code').doubleClick()
    assert.false(await editor.isEditorOpen())
    assert.deepEqual(activated, ['code'], 'a cell with no editor activates')
    await a11yAuditChecked()
  })

  test('@editTrigger="singleClick": a click opens the editor, and a click on a cell saves it', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const grid = GridHarness.named(ember(), 'Items')
    const editor = GridEditHarness.named(ember(), 'Items')
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @editTrigger="singleClick"
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(0, 'name').click()
    assert.true(await editor.isEditorOpen())
    assert.true(await editor.isEditorFocused())
    await fillIn(control, 'Bolt')
    await grid.cell(2, 'name').click()
    assert.strictEqual(items.rows[0]!.name, 'Bolt', 'the first edit is saved')
    assert.true(await editor.isEditorOpen(), 'the clicked cell is in edit')
    assert.dom(control).hasValue('Item 2')
    await fillIn(control, '')
    await grid.cell(3, 'name').click()
    assert.deepEqual(await editor.editorErrors(), ['A name is required'], 'a bad value stays open')
    assert.dom(control).hasValue('')
    await editor.pressInEditor('Escape')
    assert.false(await editor.isEditorOpen())
    await a11yAuditChecked()
  })

  test('a column editTrigger wins over the grid; "none" leaves only the keys', async function (assert) {
    const items = new EditableItems(5)
    const trigger = { qty: 'none' } as const
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const grid = GridHarness.named(ember(), 'Items')
    const editor = GridEditHarness.named(ember(), 'Items')
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @editTrigger="singleClick"
          as |g|
        >
          <ItemColumns @g={{g}} @trigger={{trigger}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(0, 'qty').click()
    assert.false(await editor.isEditorOpen(), 'a click does not open it')
    await grid.cell(0, 'qty').doubleClick()
    assert.false(await editor.isEditorOpen(), 'a double click does not open it')
    await grid.press('F2')
    assert.true(await editor.isEditorOpen(), 'F2 opens it')
    await a11yAuditChecked()
  })

  test('@editTrigger="none": no pointer edit; Enter opens the editor', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const grid = GridHarness.named(ember(), 'Items')
    const editor = GridEditHarness.named(ember(), 'Items')
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @editTrigger="none"
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await grid.cell(0, 'name').doubleClick()
    assert.false(await editor.isEditorOpen())
    await grid.press('Enter')
    assert.true(await editor.isEditorOpen())
    await a11yAuditChecked()
  })

  test('@stopEditingWhenCellsLoseFocus: the focus out of the grid saves the edit', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const editor = GridEditHarness.named(ember(), 'Items')
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          @stopEditingWhenCellsLoseFocus={{true}}
          as |g|
        >
          <ItemColumns @g={{g}} />
        </LatticeGrid>
        <button type="button" data-test-outside>Outside</button>
      </template>,
    )
    await focus(cell(0, 'name'))
    await triggerKeyEvent(cell(0, 'name'), 'keydown', 'Enter')
    await fillIn(control, 'Bolt')
    await focus('[data-test-outside]')
    assert.false(await editor.isEditorOpen(), 'the edit is over')
    assert.strictEqual(items.rows[0]!.name, 'Bolt', 'the value is saved')
    assert.dom('[data-test-outside]').isFocused('the focus stays where it went')
    await a11yAuditChecked()
  })

  test('without the option, the focus out of the grid keeps the edit open', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const editor = GridEditHarness.named(ember(), 'Items')
    await render(
      <template>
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
          <ItemColumns @g={{g}} />
        </LatticeGrid>
        <button type="button" data-test-outside>Outside</button>
      </template>,
    )
    await focus(cell(0, 'name'))
    await triggerKeyEvent(cell(0, 'name'), 'keydown', 'Enter')
    await fillIn(control, 'Bolt')
    await click('[data-test-outside]')
    assert.true(await editor.isEditorOpen())
    assert.strictEqual(items.rows[0]!.name, 'Item 0')
    await a11yAuditChecked()
  })

  test('a group row toggles on a double click and on Enter; it never opens an editor', async function (assert) {
    const byRegion = { grouping: ['region'] }
    const editing = new EditController({ onCellEdit: () => Promise.resolve() })
    const editor = GridEditHarness.named(ember(), 'Sales')
    const groupCell = '.lt-row[aria-rowindex="2"] > [aria-colindex="2"]'
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @initialState={{byRegion}}
          @label="Sales"
          @rowHeight={{32}}
          @editing={{editing}}
          as |g|
        >
          <SaleColumns @g={{g}} @editor="input" />
        </LatticeGrid>
      </template>,
    )
    await doubleClick(groupCell)
    assert.dom('.lt-row[aria-rowindex="2"]').hasAria('expanded', 'true', 'the double click toggles')
    assert.false(await editor.isEditorOpen())
    await focus(groupCell)
    await triggerKeyEvent(groupCell, 'keydown', 'Enter')
    assert.dom('.lt-row[aria-rowindex="2"]').hasAria('expanded', 'false', 'Enter toggles')
    assert.false(await editor.isEditorOpen())
    await a11yAuditChecked()
  })
})

module('Editing | start an edit from app code', function (hooks) {
  setupRenderingTest(hooks)

  test('GridStateHandle.startEditing opens and focuses the editor of a cell, also out of view', async function (assert) {
    const items = new EditableItems(40)
    const editing = new EditController({ onCellEdit: items.onCellEdit })
    const handle = LatticeGrid.stateHost()
    assert.false(handle.startEditing('i0', 'name'), 'false before the grid renders')
    await render(
      <template>
        <div style="block-size: 200px">
          <LatticeGrid
            @data={{items.rows}}
            @getRowId={{itemId}}
            @features={{rangeFeatures}}
            @tableOptions={{keepRanges}}
            @label="Items"
            @rowHeight={{32}}
            @editing={{editing}}
            @editTrigger="none"
            @stateHost={{handle}}
            as |g|
          >
            <ItemColumns @g={{g}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    const grid = GridEditHarness.named(ember(), 'Items')
    assert.true(handle.startEditing('i30', 'name'))
    await settled()
    assert.true(await grid.isEditorOpen())
    assert.true(await grid.isEditorFocused('name'), 'the focus is in the editor')
    assert.strictEqual(await grid.editor('name').inputValue(), 'Item 30')
    assert.deepEqual(await grid.activeCell(), { rowIndex: 30, column: 'name' })
    await grid.editor('name').fill('Bolt')
    await grid.editor('name').press('Enter')
    await assert.harness(grid.cell(30, 'name')).readsAs('Bolt')
    assert.false(handle.startEditing('i1', 'nope'), 'false for a column that is not there')
    assert.false(handle.startEditing('nope', 'name'), 'false for a row that is not there')
    assert.false(await grid.isEditorOpen())
    await a11yAuditChecked()
  })
})
