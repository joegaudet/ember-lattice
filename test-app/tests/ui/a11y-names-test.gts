// Each UI part has a role and a unique accessible name, so assistive technology and the
// harnesses find it by role and name.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  AdvancedFilterBuilder,
  ColumnsPanel,
  EditableHeader,
  MultiFilter,
  SideBar,
  StatusBar,
} from '@ember-lattice/ui'
import {
  AdvancedFilterHarness,
  ColumnsPanelHarness,
  MultiFilterHarness,
  SideBarHarness,
  StatusBarHarness,
} from '@ember-lattice/test-support'
import OrderColumns from 'test-app/ui/order-columns'
import { features, makePivotOrders, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { orderTable, uiColumn } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { inDarkTheme, setupPageSurface } from './page-surface.ts'

const named = (role: string, name: string) =>
  [...document.querySelectorAll(`#ember-testing [role="${role}"]`)].filter(
    el => el.getAttribute('aria-label') === name,
  )

module('UI | roles and names', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the status bar is a named status', async function (assert) {
    const rows = orderRows(20)
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:statusBar as |grid|>
            <StatusBar @table={{grid.table}} />
          </:statusBar>
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(named('status', 'Grid status').length, 1)
    assert.strictEqual(await new StatusBarHarness(ember()).total(), 'Total: 20')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the side bar is a named region with the tab list and the panel', async function (assert) {
    const rows = orderRows(5)
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:sideBar as |grid|>
            <SideBar @table={{grid.table}} @defaultPanel="columns" />
          </:sideBar>
        </LatticeGrid>
      </template>,
    )
    const [region] = named('region', 'Tool panels')
    assert.ok(region, 'a region')
    assert.ok(region?.querySelector('[role="tablist"]'), 'with the tab list')
    assert.ok(region?.querySelector('[role="tabpanel"]'), 'and the panel')
    assert.strictEqual(await new SideBarHarness(ember()).openPanel(), 'Columns')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the columns panel is a named group with the tree, Pivot mode and the zones', async function (assert) {
    // The engine form: the zones of the columns panel need the client pivot of the engine.
    const table = makePivotOrders(4)
    await render(<template><ColumnsPanel @table={{table}} /></template>)
    const [panel] = named('group', 'Column tools')
    assert.ok(panel, 'a group')
    assert.ok(panel?.querySelector('[role="tree"]'), 'with the tree')
    assert.ok(panel?.querySelector('[role="checkbox"][aria-label="Pivot mode"]'), 'Pivot mode')
    assert.strictEqual(panel?.querySelectorAll('[role="group"][data-zone]').length, 3, 'the zones')
    const harness = new ColumnsPanelHarness(ember())
    assert.strictEqual(await harness.label(), 'Columns')
    assert.true(await harness.hasZone('Values'))
    assert.false(await harness.pivotMode())
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the parts of a multi filter have their own names', async function (assert) {
    const rows = orderRows(10)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <MultiFilter @column={{uiColumn grid.table "city"}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const city = table.getColumn('city')!
    assert.strictEqual(named('group', 'Filter City').length, 1, 'one outer group')
    assert.strictEqual(named('group', 'Filter City by condition').length, 1)
    assert.strictEqual(named('group', 'Filter City by values').length, 1)
    const multi = MultiFilterHarness.named(ember(), 'City')
    await multi.condition().chooseOp('eq')
    await multi.condition().enter('Lima')
    assert.deepEqual(city.getFilterValue(), { column: 'city', op: 'eq', value: 'Lima' })
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('each group and condition of the advanced filter has a positional name', async function (assert) {
    const rows = orderRows(10)
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <AdvancedFilterBuilder @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const builder = new AdvancedFilterHarness(ember())
    const root = await builder.group('root')
    await root.addCondition()
    await root.addGroup()
    const nested = await builder.group('1')
    await nested.addCondition()
    assert.strictEqual(named('group', 'Group 1').length, 1)
    assert.strictEqual(named('group', 'Condition 1.1').length, 1)
    assert.strictEqual(named('group', 'Group 1.2').length, 1)
    assert.strictEqual(named('group', 'Condition 1.2.1').length, 1)
    await (await builder.condition('1.0')).enter('Ada')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the rename button names the label that shows', async function (assert) {
    const rows = orderRows(3)
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @label="Orders"
          as |g|
        >
          <OrderColumns @g={{g}} @headerLabel={{EditableHeader}} />
        </LatticeGrid>
      </template>,
    )
    const button = document.querySelector('#ember-testing .lt-header-edit-button')
    const text = document.querySelector('#ember-testing .lt-header-edit-text')?.textContent?.trim()
    assert.strictEqual(button?.getAttribute('aria-label'), `Rename ${text}`)
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })
})
