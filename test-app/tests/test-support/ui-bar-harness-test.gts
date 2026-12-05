// The harnesses of the status bar, the find bar, the toolbar and the quick filter.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { FindBar, FindModel, QuickFilter, StatusBar, Toolbar } from '@ember-lattice/ui'
import {
  FindBarHarness,
  QuickFilterHarness,
  StatusBarHarness,
  ToolbarHarness,
} from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, makeOrders, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from '../ui/page-surface.ts'

module('test-support | bar harnesses', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('StatusBarHarness reads each count, and null for a count that does not show', async function (assert) {
    const rows = orderRows(6)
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
    const statusBar = new StatusBarHarness(ember())
    assert.strictEqual(await statusBar.count(), 1)
    assert.strictEqual(await statusBar.total(), 'Total: 6')
    assert.strictEqual(await statusBar.filtered(), null)
    assert.strictEqual(await statusBar.selected(), null)
    assert.strictEqual(await StatusBarHarness.at(ember(), 0).stat('total'), 'Total: 6')
    await a11yAuditChecked()
  })

  test('FindBarHarness finds, counts and moves with the buttons and the keys', async function (assert) {
    // The engine form: FindModel takes the table when it is made, before a template-form grid.
    const table = makeOrders(20)
    const model = new FindModel(table)
    await render(<template><FindBar @model={{model}} /></template>)
    const findBar = new FindBarHarness(ember())
    assert.strictEqual(await findBar.matchCount(), '', 'no find text, no count')
    await findBar.find('oslo')
    assert.strictEqual(await findBar.query(), 'oslo')
    assert.strictEqual(await findBar.matchCount(), '1 of 5')
    await findBar.next()
    assert.strictEqual(await findBar.matchCount(), '2 of 5')
    await findBar.pressEnter(true)
    assert.strictEqual(await findBar.matchCount(), '1 of 5', 'Shift+Enter goes back')
    assert.true(await findBar.isInputFocused())
    await a11yAuditChecked()
  })

  test('ToolbarHarness and QuickFilterHarness', async function (assert) {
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
          <:toolbar as |grid|>
            <Toolbar @table={{grid.table}} />
            <QuickFilter @table={{grid.table}} @label="Search the orders" @debounce={{10}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const toolbar = new ToolbarHarness(ember())
    assert.strictEqual(await toolbar.density(), 'Normal')
    await toolbar.setDensity('Comfortable')
    assert.strictEqual(await toolbar.density(), 'Comfortable')
    assert.false(await toolbar.hasButton('Export CSV'), 'no export block')
    await toolbar.quickFilter.search('ben')
    assert.strictEqual(await toolbar.quickFilter.value(), 'ben')
    const own = QuickFilterHarness.named(ember(), 'Search the orders')
    assert.strictEqual(await own.label(), 'Search the orders')
    assert.strictEqual(await own.value(), 'ben', 'both show the quick filter of the table')
    await a11yAuditChecked()
  })
})
