// Editing: the grid live region announces a save, a failed save and a paste (contract section 9).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'

module('Editing | announcements', function (hooks) {
  setupRenderingTest(hooks)

  test('a save, a failed save and a paste go to the live region', async function (assert) {
    const items = new EditableItems()
    let fail = false
    const editing = new EditController({
      onCellEdit: (row, columnId, value) =>
        fail
          ? Promise.reject(new Error('The server is down'))
          : items.onCellEdit(row, columnId, value),
    })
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
    const grid = GridEditHarness.named(ember(), 'Items')
    await grid.edit(0, 'name', 'Bolt')
    assert.strictEqual(await grid.editMessage(), 'Saved Name')
    fail = true
    await grid.edit(1, 'name', 'Nut')
    assert.strictEqual(await grid.editMessage(), 'The save of Name failed: The server is down')
    fail = false
    await grid.paste('A\t5\nB\tx', { rowIndex: 2, column: 'name' })
    assert.strictEqual(await grid.editMessage(), 'Pasted 3 cells. 1 value was refused.')
    await a11yAuditChecked()
  })
})
