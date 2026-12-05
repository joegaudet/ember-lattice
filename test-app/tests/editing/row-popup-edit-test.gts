// Editing: popup edit (the editor under the cell) and full-row edit (one editor for each
// editable column over the row, one undo step).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness, RowEditorHarness } from '@ember-lattice/test-support'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'

const grid = () => GridEditHarness.named(ember(), 'Items')
const rowEditor = () => RowEditorHarness.any(ember())

module('Editing | popup and row edit', function (hooks) {
  setupRenderingTest(hooks)

  test('a popup column opens its editor under the cell', async function (assert) {
    const items = new EditableItems(5)
    const popup = ['name']
    const editing = new EditController({ onCellEdit: items.onCellEdit })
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
          <ItemColumns @g={{g}} @popup={{popup}} />
        </LatticeGrid>
      </template>,
    )
    const g = grid()
    await g.openEditor(1, 'name')
    assert.strictEqual(await g.editorMode(), 'popup')
    const a = await g.editorBounds()
    const b = await g.cell(1, 'name').self.boundingBox()
    assert.true(Math.abs(a.y - (b.y + b.height)) < 1, 'it is under the cell')
    assert.true(Math.abs(a.x - b.x) < 1, 'it starts at the cell')
    await g.editor('name').fill('Bolt')
    await g.editor('name').press('Enter')
    assert.strictEqual(await g.cell(1, 'name').text(), 'Bolt')
    await a11yAuditChecked()
  })

  test('row edit: Enter opens all fields; Tab moves between them; Enter saves one undo step', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit, rowEdit: true })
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
      </template>,
    )
    const g = grid()
    const row = rowEditor()
    await g.openEditor(0, 'qty')
    assert.strictEqual(await row.count(), 1, 'a group named Edit row 1')
    assert.strictEqual(await RowEditorHarness.named(ember(), 'Edit row 1').count(), 1)
    assert.strictEqual((await row.fieldNames()).length, 5, 'the editable columns')
    assert.strictEqual(await row.focusedField(), 'Qty', 'the field of the cell has the focus')
    assert.strictEqual(await row.field('Name').inputValue(), 'Item 0')
    const a = await row.self.boundingBox()
    const b = await g.cell(0, 'name').self.boundingBox()
    assert.true(Math.abs(a.y - b.y) < 1 && Math.abs(a.x - b.x) < 1, 'over the row')
    await row.fill('Name', 'Bolt')
    await row.fill('Qty', '7')
    await row.save('Qty')
    assert.strictEqual(await row.count(), 0, 'it closes')
    assert.strictEqual(items.rows[0]!.name, 'Bolt')
    assert.strictEqual(items.rows[0]!.qty, 7)
    assert.true(await g.isFocused(1, 'qty'), 'the focus moves down')
    await g.undo()
    assert.strictEqual(items.rows[0]!.name, 'Item 0', 'one undo restores the row')
    assert.strictEqual(items.rows[0]!.qty, 10)
    await a11yAuditChecked()
  })

  test('row edit: Escape cancels all fields; a bad value keeps the row open', async function (assert) {
    const items = new EditableItems()
    const editing = new EditController({ onCellEdit: items.onCellEdit, rowEdit: true })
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
      </template>,
    )
    const g = grid()
    const row = rowEditor()
    await g.openEditor(0, 'name')
    await row.fill('Name', 'Bolt')
    await row.cancel('Name')
    assert.strictEqual(await row.count(), 0)
    assert.strictEqual(items.rows[0]!.name, 'Item 0', 'nothing is written')
    assert.true(await g.isFocused(0, 'name'))
    await g.press('Enter')
    await row.fill('Name', '')
    await row.save('Name')
    assert.strictEqual(await row.count(), 1, 'a bad value keeps it open')
    assert.deepEqual(await row.errors(), ['Name: A name is required'])
    await a11yAuditChecked()
  })
})
