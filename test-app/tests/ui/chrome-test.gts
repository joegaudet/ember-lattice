// The side bar, the status bar, the toolbar and find.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, fillIn, find, render, settled, triggerKeyEvent } from '@ember/test-helpers'
import { FindBar, FindModel, SideBar, StatusBar, Toolbar } from '@ember-lattice/ui'
import ListStyles from 'test-app/list/list-styles'
import { makeOrders } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | side bar', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the tabs open the columns panel and the filters panel', async function (assert) {
    const table = makeOrders(5)
    await render(
      <template>
        <ListStyles />
        <SideBar @table={{table}} />
      </template>,
    )
    assert.dom('[role="tablist"]').hasAria('label', 'Tool panels')
    assert.dom('[role="tab"]').exists({ count: 2 })
    assert.dom('[role="tabpanel"]:not([hidden])').doesNotExist('closed at first')
    await click('[role="tab"][data-panel="columns"]')
    assert.dom('[role="tabpanel"]:not([hidden]) [role="tree"]').exists()
    await click('[role="tab"][data-panel="filters"]')
    assert.dom('[role="tabpanel"]:not([hidden]) [aria-label="Filter Customer"]').exists()
    assert.dom('[role="tabpanel"]:not([hidden]) [aria-label="Filter City"]').exists()
    await click('[role="tab"][data-panel="filters"]')
    assert.dom('[role="tabpanel"]:not([hidden])').doesNotExist('a second click closes it')
    await a11yAuditChecked()
  })
})

module('UI | status bar', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('it counts the total, filtered and selected rows, and yields a slot', async function (assert) {
    const table = makeOrders(20)
    await render(
      <template>
        <StatusBar @table={{table}}><span class="agg">Sum: 5</span></StatusBar>
      </template>,
    )
    assert.dom('.lt-status-bar').hasText('Total: 20 Sum: 5')
    table.getColumn('customer')!.setFilterValue({ column: 'customer', op: 'eq', value: 'Ada' })
    table.setRowSelection({ o0: true, o5: true })
    await settled()
    assert.dom('[data-stat="total"]').hasText('Total: 20')
    assert.dom('[data-stat="filtered"]').hasText('Filtered: 4')
    assert.dom('[data-stat="selected"]').hasText('Selected: 2')
    await a11yAuditChecked()
  })
})

module('UI | toolbar', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('a toolbar with the quick filter, the density switch and an export slot', async function (assert) {
    const table = makeOrders(20)
    const grid = () => document.querySelector<HTMLElement>('#ember-testing .lt-grid-root')
    await render(
      <template>
        <div class="lt-grid-root"><div class="lt-grid" data-lt-density="normal"></div></div>
        <Toolbar @table={{table}} @grid={{grid}}>
          <:export><button type="button">Export CSV</button></:export>
        </Toolbar>
      </template>,
    )
    assert.dom('[role="toolbar"]').hasAria('label', 'Grid tools')
    assert.dom('[role="toolbar"] input[type="search"]').exists()
    assert.dom('[role="toolbar"] button:not([role])').hasText('Export CSV')
    await click('[role="radio"][data-density="compact"]')
    assert.dom('.lt-grid').hasAttribute('data-lt-density', 'compact')
    assert.dom('[role="radio"][data-density="compact"]').hasAria('checked', 'true')
    await a11yAuditChecked()
  })
})

module('UI | find', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the find model searches the cell text, with next and previous', function (assert) {
    const table = makeOrders(20)
    const model = new FindModel(table)
    model.query = 'lima'
    assert.strictEqual(model.count, 5)
    assert.deepEqual(model.current, { rowId: 'o2', columnId: 'city' })
    assert.strictEqual(model.matchAt('o2', 'city'), 'current')
    assert.strictEqual(model.matchAt('o6', 'city'), 'match')
    assert.strictEqual(model.matchAt('o6', 'customer'), undefined)
    model.previous()
    assert.deepEqual(model.current, { rowId: 'o18', columnId: 'city' }, 'previous wraps')
    model.next()
    model.next()
    assert.deepEqual(model.current, { rowId: 'o6', columnId: 'city' })
    model.query = ''
    assert.strictEqual(model.count, 0)
    assert.strictEqual(model.current, undefined)
  })

  test('the find bar shows the count, and Enter goes to the next match', async function (assert) {
    const table = makeOrders(20)
    const model = new FindModel(table)
    await render(<template><FindBar @model={{model}} /></template>)
    assert.dom('[role="search"]').exists()
    await fillIn('input[aria-label="Find"]', 'lima')
    assert.dom('[role="status"]').hasText('1 of 5')
    await triggerKeyEvent('input[aria-label="Find"]', 'keydown', 'Enter')
    assert.dom('[role="status"]').hasText('2 of 5')
    await click('button[aria-label="Previous match"]')
    await click('button[aria-label="Previous match"]')
    assert.dom('[role="status"]').hasText('5 of 5')
    assert.ok(find('button[aria-label="Next match"]'))
    await a11yAuditChecked()
  })
})
