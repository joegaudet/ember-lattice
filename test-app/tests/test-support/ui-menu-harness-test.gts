// The harnesses of the column menu and of the menu it opens.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { ColumnMenu } from '@ember-lattice/ui'
import { ColumnMenuHarness, MenuHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { orderTable, uiColumn } from 'test-app/grid/table-of'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from '../ui/page-surface.ts'

module('test-support | ColumnMenuHarness and MenuHarness', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it finds the button by the column name, opens the menu and chooses an item', async function (assert) {
    const rows = orderRows(5)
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
              <span>City</span>
              <ColumnMenu @column={{uiColumn grid.table "city"}} />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const table = orderTable(host)
    const env = ember()
    const button = ColumnMenuHarness.named(env, 'City')
    assert.true(await button.isTabStop(), 'out of a grid, the button is a tab stop')
    assert.false(await new MenuHarness(env).isOpen(), 'no menu at first')
    const menu = await button.open()
    assert.true((await menu.items()).includes('Group by City'))
    await menu.choose('Group by City')
    assert.false(await menu.isOpen(), 'the menu closes')
    assert.deepEqual(table.atoms.grouping.get(), ['city'])
    await button.choose('Filter…')
    assert.true(await button.isFilterOpen())
    assert.strictEqual((await button.setFilter().values()).length, 4, 'the set filter of City')
    await a11yAuditChecked()
  })
})
