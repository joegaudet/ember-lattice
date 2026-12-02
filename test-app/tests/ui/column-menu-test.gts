// The column menu: sort, pin, hide, group by and filter, in a Joinery dropdown menu.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, fillIn, findAll, render, triggerKeyEvent } from '@ember/test-helpers'
import { ColumnMenu } from '@ember-lattice/ui'
import { makeOrders } from 'test-app/ui/fixtures'
import UiStyles from 'test-app/ui/ui-styles'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const trigger = 'button[aria-label="Amount column menu"]'

// The menu opens on pointerdown (as Radix's), or on Enter (the APG menu button).
const open = () => triggerKeyEvent(trigger, 'keydown', 'Enter')

async function choose(label: string) {
  await open()
  const item = findAll('[role^="menuitem"]').find(el => el.textContent?.trim() === label)
  if (!item) throw new Error(`no menu item "${label}"`)
  await click(item)
}

module('UI | column menu', function (hooks) {
  setupRenderingTest(hooks)

  test('it opens a menu of column actions', async function (assert) {
    const table = makeOrders(10)
    const column = table.getColumn('amount')!
    await render(
      <template>
        <UiStyles /><div class="lt-header-cell"><span>Amount</span><ColumnMenu
            @column={{column}}
          /></div>
      </template>,
    )
    assert.dom(trigger).hasAria('haspopup', 'menu')
    await open()
    assert.dom('[role="menu"]').exists()
    assert.deepEqual(
      findAll('[role^="menuitem"]').map(el => el.textContent?.trim()),
      [
        'Sort ascending',
        'Sort descending',
        'Clear sort',
        'Pin to start',
        'Pin to end',
        'No pin',
        'Group by Amount',
        'Hide column',
        'Filter…',
      ],
    )
    await a11yAuditChecked()
  })

  test('the items write sort, pin, group and visibility state', async function (assert) {
    const table = makeOrders(10)
    const column = table.getColumn('amount')!
    await render(
      <template>
        <UiStyles /><div class="lt-header-cell"><span>Amount</span><ColumnMenu
            @column={{column}}
          /></div>
      </template>,
    )
    await choose('Sort descending')
    assert.strictEqual(column.getIsSorted(), 'desc')
    await choose('Sort ascending')
    assert.strictEqual(column.getIsSorted(), 'asc')
    await choose('Clear sort')
    assert.false(column.getIsSorted())
    await choose('Pin to end')
    assert.strictEqual(column.getIsPinned(), 'end')
    await choose('No pin')
    assert.false(column.getIsPinned())
    await choose('Group by Amount')
    assert.deepEqual(table.atoms.grouping.get(), ['amount'])
    await choose('Hide column')
    assert.false(column.getIsVisible())
    await a11yAuditChecked()
  })

  test('Filter… opens the filter UI of the column in a popover', async function (assert) {
    const table = makeOrders(10)
    const column = table.getColumn('amount')!
    await render(
      <template>
        <UiStyles /><div class="lt-header-cell"><span>Amount</span><ColumnMenu
            @column={{column}}
          /></div>
      </template>,
    )
    await choose('Filter…')
    assert.dom('[role="dialog"]').exists()
    assert.dom('[role="dialog"] input[aria-label="Filter value"]').hasAttribute('type', 'number')
    await fillIn('[role="dialog"] input[aria-label="Filter value"]', '30')
    assert.deepEqual(column.getFilterValue(), { column: 'amount', op: 'eq', value: 30 })
    await a11yAuditChecked()
  })
})
