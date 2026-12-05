// The chrome of a template-form grid (ADR 0028, FR-9): the grid owns its table, so the toolbar,
// the status bar, the side bar and the context menu get it from the grid API of their block.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, findAll, render, triggerEvent } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { SideBar, StatusBar, Toolbar } from '@ember-lattice/ui'
import { StatusBarHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import { uiTable } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

interface Order {
  id: string
  customer: string
  total: number
}

const orders: Order[] = Array.from({ length: 6 }, (_, i) => ({
  id: `o${i}`,
  customer: `Customer ${i}`,
  total: i * 10,
}))

const columnCount = (table: { getAllLeafColumns(): ReadonlyArray<unknown> }) =>
  table.getAllLeafColumns().length

module('UI | template form chrome', function (hooks) {
  setupRenderingTest(hooks)

  test('the status bar block gets the table of the grid', async function (assert) {
    await render(
      <template>
        <LatticeGrid @data={{orders}} @label="Orders" @rowHeight={{32}}>
          <:columns as |g|>
            <g.SelectionColumn />
            <g.Column @id="customer" @label="Customer" />
          </:columns>
          <:statusBar as |grid|><StatusBar @table={{uiTable grid.table}} /></:statusBar>
        </LatticeGrid>
      </template>,
    )
    const statusBar = new StatusBarHarness(ember())
    const boxes = findAll('.lt-body [role="checkbox"]')
    for (const box of boxes.slice(0, 3)) await click(box)
    assert.strictEqual(await statusBar.selected(), 'Selected: 3')
    assert.dom('.lt-status-bar-region').exists('the block renders after the grid root')
    await a11yAuditChecked()
  })

  test('the toolbar, side bar and context menu blocks get the grid API', async function (assert) {
    await render(
      <template>
        <LatticeGrid @data={{orders}} @label="Orders" @rowHeight={{32}}>
          <:columns as |g|>
            <g.Column @id="customer" @label="Customer" />
            <g.Column @id="total" @label="Total" />
          </:columns>
          <:toolbar as |grid|><Toolbar
              @table={{uiTable grid.table}}
              @grid={{grid.root}}
            /></:toolbar>
          <:sideBar as |grid|><SideBar @table={{uiTable grid.table}} /></:sideBar>
          <:contextMenu as |menu|>
            {{#if menu.target}}<p class="menu-columns">{{columnCount menu.table}}</p>{{/if}}
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-toolbar-region').exists('the toolbar renders before the grid root')
    assert.dom('.lt-toolbar-region + .lt-grid-root').exists()
    assert.dom('.lt-grid-root .lt-side-bar-region').exists()
    await triggerEvent(
      '.lt-body .lt-row[aria-rowindex="2"] [data-column-id="total"]',
      'contextmenu',
    )
    assert.dom('.menu-columns').hasText('2', 'the context menu API has the table')
    await a11yAuditChecked()
  })
})
