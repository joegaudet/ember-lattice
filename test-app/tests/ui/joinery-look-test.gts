// The UI chrome renders Joinery's styled components (`@ember-joinery/ember`), so `joinery.css`
// styles it: each part has the `data-slot` of its Joinery component. The roles and names stay the
// same, and the other UI tests check them through the harnesses.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  AdvancedFilterBuilder,
  ColumnMenu,
  ColumnsPanel,
  ConditionFilter,
  EMPTY_PIVOT,
  FindBar,
  FindModel,
  FloatingFilter,
  GridContextMenu,
  GroupFilter,
  SetFilter,
  SideBar,
  Toolbar,
} from '@ember-lattice/ui'
import type { PivotState } from '@ember-lattice/ui'
import {
  ColumnMenuHarness,
  ColumnsPanelHarness,
  ContextMenuHarness,
  GridHarness,
  SideBarHarness,
} from '@ember-lattice/test-support'
import { makeOrders, makePivotOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { inDarkTheme, setupPageSurface } from './page-surface.ts'

const slots = (selector: string) =>
  [...document.querySelectorAll(`#ember-testing ${selector}`)].map(el =>
    el.getAttribute('data-slot'),
  )

class Pivot {
  @tracked state: PivotState = {
    ...EMPTY_PIVOT,
    rowGroupCols: [{ id: 'city', displayName: 'City', field: 'city' }],
    valueCols: [{ id: 'amount', displayName: 'Amount', field: 'amount', aggFunc: 'sum' }],
  }
  set = (next: PivotState) => (this.state = next)
}

module('UI | Joinery look', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the side bar is a Joinery Tabs; the columns tree shows Joinery checkboxes', async function (assert) {
    const table = makeOrders(5)
    await render(<template><SideBar @table={{table}} @defaultPanel="columns" /></template>)
    assert.dom('.lt-side-bar').hasAttribute('data-slot', 'tabs')
    assert.deepEqual(slots('[role="tab"]'), ['tabs-trigger', 'tabs-trigger'])
    assert.dom('[role="tablist"]').hasAttribute('data-slot', 'tabs-list')
    assert.dom('[role="tabpanel"]').hasAttribute('data-slot', 'tabs-content')
    const items = [...document.querySelectorAll('#ember-testing [role="treeitem"]')]
    assert.true(items.length > 0)
    for (const item of items) {
      assert.false(/[☑☐▣]/u.test(item.textContent ?? ''), 'no check glyph')
      const box = item.querySelector('[data-slot="checkbox"]')
      assert.strictEqual(box?.getAttribute('aria-hidden'), 'true', 'a decorative checkbox')
    }
    assert.strictEqual(
      await new ColumnsPanelHarness(ember()).item('City').checked(),
      'true',
      'the item keeps aria-checked',
    )
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the zones: Pivot mode is a Joinery checkbox, a chip is a badge with Joinery selects and button', async function (assert) {
    const table = makePivotOrders(4)
    const pivot = new Pivot()
    await render(
      <template>
        <ColumnsPanel @table={{table}} @pivot={{pivot.state}} @onPivotChange={{pivot.set}} />
      </template>,
    )
    assert.deepEqual(slots('[role="checkbox"][aria-label="Pivot mode"]'), ['checkbox'])
    assert.deepEqual(slots('.lt-drop-chip'), ['badge', 'badge'])
    assert.deepEqual(slots('.lt-drop-chip select'), ['native-select', 'native-select'])
    assert.deepEqual(slots('.lt-drop-chip button'), ['button', 'button'])
    assert.dom('.lt-drop-chip button svg').exists({ count: 2 }, 'an icon, not a ✕ glyph')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the filters use Joinery inputs, native selects and checkboxes', async function (assert) {
    const table = makeOrders(10)
    const customer = table.getColumn('customer')!
    const city = table.getColumn('city')!
    await render(
      <template>
        <ConditionFilter @column={{customer}} />
        <SetFilter @column={{city}} />
        <FloatingFilter @column={{customer}} />
      </template>,
    )
    assert.deepEqual(slots('.lt-condition-filter select'), ['native-select'])
    assert.deepEqual(slots('.lt-condition-filter input'), ['input'])
    assert.deepEqual(slots('.lt-set-filter input'), ['input'])
    assert.deepEqual(slots('.lt-set-filter [role="checkbox"]'), ['checkbox'])
    assert.dom('.lt-set-filter [role="checkbox"]').doesNotIncludeText('✓')
    assert.deepEqual(slots('.lt-floating-filter'), ['input'])
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the advanced filter builder uses Joinery selects and buttons', async function (assert) {
    const table = makeOrders(10)
    await render(<template><AdvancedFilterBuilder @table={{table}} /></template>)
    assert.deepEqual(slots('.lt-advanced-filter select'), ['native-select'])
    assert.deepEqual(slots('.lt-advanced-filter button'), ['button', 'button', 'button', 'button'])
    assert.dom('[data-action="apply"]').hasAttribute('data-variant', 'default')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the group filter select is a Joinery native select', async function (assert) {
    const table = makeOrders(10)
    table.setGrouping(['city', 'customer'])
    await render(<template><GroupFilter @table={{table}} /></template>)
    assert.deepEqual(slots('.lt-group-filter > div > select, .lt-group-filter > select'), [
      'native-select',
    ])
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the toolbar and the find bar: Joinery input, buttons and icons', async function (assert) {
    const table = makeOrders(10)
    const model = new FindModel(table)
    await render(
      <template>
        <Toolbar @table={{table}} />
        <FindBar @model={{model}} />
      </template>,
    )
    assert.deepEqual(slots('.lt-quick-filter'), ['input'])
    assert.deepEqual(slots('.lt-density [role="radio"]'), ['button', 'button', 'button'])
    assert.deepEqual(slots('.lt-find input'), ['input'])
    assert.deepEqual(slots('.lt-find button'), ['button', 'button'])
    assert.dom('.lt-find button svg').exists({ count: 2 }, 'icons, not arrow glyphs')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the column menu is a Joinery dropdown menu with a ghost icon button', async function (assert) {
    const table = makeOrders(5)
    const city = table.getColumn('city')!
    await render(<template><ColumnMenu @column={{city}} /></template>)
    assert.dom('.lt-column-menu-trigger').hasClass('jn-button')
    assert.dom('.lt-column-menu-trigger').hasAttribute('data-variant', 'ghost')
    assert.dom('.lt-column-menu-trigger svg').exists('an icon, not a ⋮ glyph')
    await ColumnMenuHarness.named(ember(), 'City').open()
    assert.dom('[role="menu"]').hasAttribute('data-slot', 'dropdown-menu-content')
    // The menu is in the top layer, outside the test container. It fades in: wait for it.
    const menu = document.querySelector<HTMLElement>('[role="menu"]')!
    await Promise.all(menu.getAnimations().map(a => a.finished.catch(() => undefined)))
    await a11yAuditChecked(menu)
    await inDarkTheme(() => a11yAuditChecked(menu))
  })

  test('the context menu has the Joinery context menu look', async function (assert) {
    const table = makeOrders(5)
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}}>
          <:contextMenu as |menu|>
            <GridContextMenu @menu={{menu}}>
              <:export as |m|><m.Item>Export CSV</m.Item></:export>
            </GridContextMenu>
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    const menu = new ContextMenuHarness(ember())
    await menu.openOn(GridHarness.named(ember(), 'Orders').cell(1, 'customer'))
    assert.dom('[role="menu"]').hasAttribute('data-slot', 'context-menu-content')
    const items = [...document.querySelectorAll('[role="menu"] [role="menuitem"]')]
    assert.true(items.length > 0)
    for (const item of items)
      assert.strictEqual(item.getAttribute('data-slot'), 'context-menu-item')
    assert
      .dom('[role="menu"] [role="menuitemcheckbox"]')
      .hasAttribute('data-slot', 'context-menu-checkbox-item')
    assert
      .dom('[role="menu"] [role="separator"]')
      .hasAttribute('data-slot', 'context-menu-separator')
    assert.dom('.lt-body [data-slot]:not(.lt-row), .lt-body [class*="jn-"]').doesNotExist()
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })

  test('the side bar in a grid puts nothing of Joinery in the rows', async function (assert) {
    const table = makeOrders(5)
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}}>
          <:sideBar><SideBar @table={{table}} @defaultPanel="filters" /></:sideBar>
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(await new SideBarHarness(ember()).openPanel(), 'Filters')
    assert.dom('.lt-body [class*="jn-"]').doesNotExist('no Joinery class in the body')
    await a11yAuditChecked()
    await inDarkTheme(() => a11yAuditChecked())
  })
})
