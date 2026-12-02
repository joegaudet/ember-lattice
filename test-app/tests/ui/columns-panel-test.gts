// The columns tool panel: an APG tree of the column groups, with visibility, reorder by drag
// and by keyboard, and a row group drop zone.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, findAll, focus, render, triggerEvent, triggerKeyEvent } from '@ember/test-helpers'
import { ColumnsPanel } from '@ember-lattice/ui'
import { makeOrders } from 'test-app/ui/fixtures'
import UiStyles from 'test-app/ui/ui-styles'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const item = (id: string) => `[role="treeitem"][data-column-id="${id}"]`
const leafOrder = (table: ReturnType<typeof makeOrders>) => table.getAllLeafColumns().map(c => c.id)

module('UI | columns panel', function (hooks) {
  setupRenderingTest(hooks)

  test('a tree of the columns: checking an item sets the visibility', async function (assert) {
    const table = makeOrders(5)
    await render(<template><UiStyles /><ColumnsPanel @table={{table}} /></template>)
    assert.dom('[role="tree"]').hasAria('label', 'Columns')
    assert.deepEqual(
      findAll('[role="treeitem"]').map(el => el.getAttribute('data-column-id')),
      ['who', 'customer', 'city', 'amount', 'placed', 'sku'],
    )
    assert.dom(item('who')).hasAria('expanded', 'true')
    assert.dom(item('customer')).hasAria('level', '2')
    assert.strictEqual(findAll('[role="treeitem"][tabindex="0"]').length, 1, 'one tab stop')
    await click(`${item('city')} .lt-columns-label`)
    assert.false(table.getColumn('city')!.getIsVisible())
    assert.dom(item('city')).hasAria('checked', 'false')
    assert.dom(item('who')).hasAria('checked', 'mixed')
    await click(`${item('who')} .lt-columns-label`)
    assert.true(table.getColumn('city')!.getIsVisible(), 'a group checks all its columns')
    await a11yAuditChecked()
  })

  test('the keyboard moves, toggles, collapses and reorders', async function (assert) {
    const table = makeOrders(5)
    await render(<template><UiStyles /><ColumnsPanel @table={{table}} /></template>)
    await focus(item('who'))
    await triggerKeyEvent(item('who'), 'keydown', 'ArrowDown')
    assert.dom(item('customer')).isFocused()
    await triggerKeyEvent(item('customer'), 'keydown', ' ')
    assert.false(table.getColumn('customer')!.getIsVisible(), 'Space toggles')
    await triggerKeyEvent(item('customer'), 'keydown', 'ArrowDown', { altKey: true })
    assert.deepEqual(leafOrder(table), ['city', 'customer', 'amount', 'placed', 'sku'])
    assert.dom(item('customer')).isFocused('the moved item keeps the focus')
    await triggerKeyEvent(item('customer'), 'keydown', 'ArrowLeft')
    assert.dom(item('who')).isFocused('Left goes to the parent')
    await triggerKeyEvent(item('who'), 'keydown', 'ArrowLeft')
    assert.dom(item('who')).hasAria('expanded', 'false')
    assert.dom(item('city')).doesNotExist()
    await a11yAuditChecked()
  })

  test('drag to reorder, and drag to the row group zone', async function (assert) {
    const table = makeOrders(5)
    await render(<template><UiStyles /><ColumnsPanel @table={{table}} /></template>)
    const data = new DataTransfer()
    await triggerEvent(item('sku'), 'dragstart', { dataTransfer: data })
    await triggerEvent(item('amount'), 'dragover', { dataTransfer: data })
    await triggerEvent(item('amount'), 'drop', { dataTransfer: data })
    assert.deepEqual(leafOrder(table), ['customer', 'city', 'sku', 'amount', 'placed'])
    await triggerEvent(item('city'), 'dragstart', { dataTransfer: data })
    await triggerEvent('[data-zone="group"]', 'drop', { dataTransfer: data })
    assert.deepEqual(table.atoms.grouping.get(), ['city'])
    assert.dom('[data-zone="group"]').includesText('City')
    await click('[data-zone="group"] button[aria-label="Remove City"]')
    assert.deepEqual(table.atoms.grouping.get(), [])
    await a11yAuditChecked()
  })
})
