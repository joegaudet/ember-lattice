// The UI on the Grid extension points (contract section 9): the column menu in the header slot,
// the floating filter row, find with scroll to the match, and the side bar region.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  fillIn,
  find,
  findAll,
  render,
  triggerKeyEvent,
  waitUntil,
} from '@ember/test-helpers'
import { LatticeGrid } from '@ember-lattice/ember'
import { FindBar, FindModel, GridFloatingFilter, SideBar } from '@ember-lattice/ui'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`

module('UI | on the grid', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('GridColumnMenu in the header slot: no tab stop, F2 reaches it, a click does not sort', async function (assert) {
    const table = makeOrders(10, undefined, { headerMenus: true })
    await render(
      <template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>,
    )
    const trigger = `${header('amount')} .lt-header-slot button[aria-label="Amount column menu"]`
    assert.dom(trigger).hasAttribute('tabindex', '-1', 'not a tab stop')
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await triggerKeyEvent(trigger, 'keydown', 'Enter')
    const item = findAll('[role^="menuitem"]').find(el => el.textContent?.trim() === 'Pin to end')
    await click(item!)
    assert.strictEqual(table.getColumn('amount')!.getIsPinned(), 'end', 'the menu pins')
    assert.false(table.getColumn('amount')!.getIsSorted(), 'no sort from the menu clicks')
    await triggerKeyEvent(header('amount'), 'keydown', 'F2')
    assert.dom(trigger).isFocused('F2 moves the focus to the menu button')
    await a11yAuditChecked()
  })

  test('GridFloatingFilter in the floating row writes the column filter', async function (assert) {
    const table = makeOrders(20)
    await render(
      <template>
        <LatticeGrid
          @table={{table}}
          @label="Orders"
          @rowHeight={{32}}
          @floatingFilter={{GridFloatingFilter}}
        />
      </template>,
    )
    assert.dom('.lt-grid').hasAria('rowcount', '23', '20 rows, 2 header rows and the floating row')
    const input = '.lt-floating-row [data-column-id="amount"] input'
    assert.dom(input).hasAttribute('tabindex', '-1').hasAria('label', 'Filter Amount')
    await fillIn(input, '>= 150')
    assert.deepEqual(table.getColumn('amount')!.getFilterValue(), {
      column: 'amount',
      op: 'gte',
      value: 150,
    })
    assert.dom('.lt-live [data-live="count"]').hasText('5 rows', 'the live region counts')
    await a11yAuditChecked()
  })

  test('FindBar with @grid marks the matches and scrolls to the current one', async function (assert) {
    const table = makeOrders(500)
    const model = new FindModel(table)
    const handle = LatticeGrid.stateHost()
    await render(
      <template>
        <FindBar @model={{model}} @grid={{handle}} />
        <div style="block-size: 300px; display: grid">
          <LatticeGrid
            @table={{table}}
            @label="Orders"
            @rowHeight={{32}}
            @find={{model}}
            @stateHost={{handle}}
          />
        </div>
      </template>,
    )
    await fillIn('.lt-find input', 'SKU-0420')
    // The rows in view change on the scroll event, after the render.
    await waitUntil(() => find('.lt-body .lt-row[data-row-id="o419"]'))
    const row = '.lt-body .lt-row[data-row-id="o420"]'
    assert.dom(row).exists('the grid scrolled to the match')
    assert.dom('.lt-body .lt-row[data-row-id="o419"]').exists('the rows near it are rendered')
    assert.dom(`${row} [data-column-id="sku"]`).hasAttribute('data-find-match', 'current')
    assert.dom(`${row} [data-column-id="sku"]`).hasAttribute('tabindex', '0')
    assert.dom('.lt-find input').isFocused('the focus stays in the find input')
    await fillIn('.lt-find input', 'Ada')
    await waitUntil(() => find('.lt-body .lt-row[data-row-id="o5"]'))
    assert
      .dom('[data-row-id="o0"] [data-column-id="customer"]')
      .hasAttribute('data-find-match', 'current')
    assert
      .dom('[data-row-id="o5"] [data-column-id="customer"]')
      .hasAttribute('data-find-match', 'match')
    await a11yAuditChecked()
  })

  test('SideBar in the sideBar block sits beside the grid', async function (assert) {
    const table = makeOrders(5)
    await render(
      <template>
        <ListStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}}>
          <:sideBar><SideBar @table={{table}} /></:sideBar>
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid-root > .lt-side-bar-region [role="tablist"]').exists()
    const grid = find('.lt-grid')!.getBoundingClientRect()
    const side = find('.lt-side-bar-region')!.getBoundingClientRect()
    assert.true(side.left >= grid.right - 1, 'the side bar is at the inline end')
    await click('[role="tab"][data-panel="columns"]')
    assert.dom('.lt-side-bar-region [role="tree"]').exists()
    await a11yAuditChecked()
  })
})
