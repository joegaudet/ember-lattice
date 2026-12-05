// The column menu: sort, pin, hide, group by and filter, in a Joinery dropdown menu.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { ColumnMenu } from '@ember-lattice/ui'
import { ColumnMenuHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { orderTable, uiColumn } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | column menu', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it opens a menu of column actions', async function (assert) {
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
            <div class="lt-header-cell">
              <span>Amount</span>
              <ColumnMenu @column={{uiColumn grid.table "amount"}} />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const menu = ColumnMenuHarness.named(ember(), 'Amount')
    assert.strictEqual(await menu.popup(), 'menu')
    const open = await menu.open()
    assert.true(await open.isOpen())
    assert.deepEqual(await open.items(), [
      'Sort ascending',
      'Sort descending',
      'Clear sort',
      'Pin to start',
      'Pin to end',
      'No pin',
      'Group by Amount',
      'Hide column',
      'Filter…',
    ])
    await a11yAuditChecked()
  })

  test('the items write sort, pin, group and visibility state', async function (assert) {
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
            <div class="lt-header-cell">
              <span>Amount</span>
              <ColumnMenu @column={{uiColumn grid.table "amount"}} />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('amount')!
    const menu = ColumnMenuHarness.named(ember(), 'Amount')
    await menu.choose('Sort descending')
    assert.strictEqual(column.getIsSorted(), 'desc')
    await menu.choose('Sort ascending')
    assert.strictEqual(column.getIsSorted(), 'asc')
    await menu.choose('Clear sort')
    assert.false(column.getIsSorted())
    await menu.choose('Pin to end')
    assert.strictEqual(column.getIsPinned(), 'end')
    await menu.choose('No pin')
    assert.false(column.getIsPinned())
    await menu.choose('Group by Amount')
    assert.deepEqual(table.atoms.grouping.get(), ['amount'])
    await menu.choose('Hide column')
    assert.false(column.getIsVisible())
    await a11yAuditChecked()
  })

  test('Filter… opens the filter UI of the column in a popover', async function (assert) {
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
            <div class="lt-header-cell">
              <span>Amount</span>
              <ColumnMenu @column={{uiColumn grid.table "amount"}} />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const column = table.getColumn('amount')!
    const menu = ColumnMenuHarness.named(ember(), 'Amount')
    await menu.choose('Filter…')
    assert.true(await menu.isFilterOpen())
    const filter = menu.conditionFilter()
    assert.strictEqual(await filter.inputType(), 'number')
    await filter.enter('30')
    assert.deepEqual(column.getFilterValue(), { column: 'amount', op: 'eq', value: 30 })
    await a11yAuditChecked()
  })
})
