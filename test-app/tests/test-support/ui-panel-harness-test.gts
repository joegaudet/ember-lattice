// The harnesses of the side bar, the filters panel and the columns panel.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { ColumnsPanel, SideBar } from '@ember-lattice/ui'
import { ColumnsPanelHarness, SideBarHarness } from '@ember-lattice/test-support'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders, makePivotOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from '../ui/page-surface.ts'

module('test-support | panel harnesses', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('SideBarHarness opens the panels; FiltersPanelHarness gives the filters', async function (assert) {
    const table = makeOrders(8)
    await render(
      <template>
        <ListStyles />
        <SideBar @table={{table}} @defaultPanel="filters" />
      </template>,
    )
    const sideBar = new SideBarHarness(ember())
    assert.strictEqual(await sideBar.openPanel(), 'Filters', 'the default panel')
    const filters = sideBar.filters()
    assert.true(await filters.hasFilter('Amount'))
    assert.false(await filters.hasFilter('Who'), 'a group column has no filter')
    await filters.conditionFilter('Amount').enter('40')
    assert.deepEqual(table.getColumn('amount')!.getFilterValue(), {
      column: 'amount',
      op: 'eq',
      value: 40,
    })
    assert.strictEqual(await filters.setFilter('City').count(), 1)
    await sideBar.toggle('Columns')
    assert.strictEqual(await sideBar.openPanel(), 'Columns')
    assert.deepEqual((await sideBar.columns().itemIds()).slice(0, 2), ['who', 'customer'])
    await a11yAuditChecked()
  })

  test('ColumnsPanelHarness drives the tree, the zones, the chips and pivot mode', async function (assert) {
    const table = makePivotOrders(6)
    await render(<template><ColumnsPanel @table={{table}} /></template>)
    const panel = new ColumnsPanelHarness(ember())
    assert.false(await panel.pivotMode())
    assert.true(await panel.hasZone('Column labels'), 'the engine can pivot')
    const sku = panel.item('SKU')
    assert.strictEqual(await sku.columnId(), 'sku')
    assert.strictEqual(await sku.expanded(), null, 'a leaf')
    assert.strictEqual(await sku.level(), 1)
    assert.strictEqual(await sku.checked(), 'true')
    assert.true(await panel.item('Who').isTabStop())
    await sku.toggle()
    assert.strictEqual(await sku.checked(), 'false')
    await sku.dragToZone('Row groups')
    await panel.item('Placed').press('G', { altKey: true })
    const groups = panel.zone('Row groups')
    assert.deepEqual(await groups.columns(), ['SKU', 'Placed'])
    await groups.chip('Placed').move('up')
    assert.deepEqual(await groups.columns(), ['Placed', 'SKU'])
    assert.true(await groups.chip('Placed').isFocused())
    await panel.item('Amount').press('V', { altKey: true })
    const amount = panel.zone('Values').chip('Amount')
    assert.strictEqual(await amount.aggregate(), 'sum')
    assert.strictEqual(await amount.showAs(), '')
    await amount.setShowAs('percentOfGrandTotal')
    assert.strictEqual(await amount.showAs(), 'percentOfGrandTotal')
    await groups.chip('SKU').remove()
    assert.deepEqual(await groups.columns(), ['Placed'])
    await panel.togglePivotMode()
    assert.true(await panel.pivotMode())
    await a11yAuditChecked()
  })
})
