// The side bar, the status bar, the toolbar and find.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { FindBar, FindModel, SideBar, StatusBar, Toolbar } from '@ember-lattice/ui'
import {
  FindBarHarness,
  SideBarHarness,
  StatusBarHarness,
  ToolbarHarness,
} from '@ember-lattice/test-support'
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
    const sideBar = new SideBarHarness(ember())
    assert.strictEqual(await sideBar.label(), 'Tool panels')
    assert.deepEqual(await sideBar.tabs(), ['Columns', 'Filters'])
    assert.strictEqual(await sideBar.openPanel(), null, 'closed at first')
    await sideBar.toggle('Columns')
    assert.strictEqual(await sideBar.openPanel(), 'Columns')
    assert.strictEqual(await sideBar.columns().count(), 1, 'the columns tree')
    await sideBar.toggle('Filters')
    assert.true(await sideBar.filters().hasFilter('Customer'))
    assert.true(await sideBar.filters().hasFilter('City'))
    await sideBar.toggle('Filters')
    assert.strictEqual(await sideBar.openPanel(), null, 'a second click closes it')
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
    const statusBar = new StatusBarHarness(ember())
    assert.strictEqual(await statusBar.text(), 'Total: 20 Sum: 5')
    assert.strictEqual(await statusBar.filtered(), null, 'no filter: no filtered count')
    table.getColumn('customer')!.setFilterValue({ column: 'customer', op: 'eq', value: 'Ada' })
    table.setRowSelection({ o0: true, o5: true })
    await settled()
    assert.strictEqual(await statusBar.total(), 'Total: 20')
    assert.strictEqual(await statusBar.filtered(), 'Filtered: 4')
    assert.strictEqual(await statusBar.selected(), 'Selected: 2')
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
    const toolbar = new ToolbarHarness(ember())
    assert.strictEqual(await toolbar.label(), 'Grid tools')
    assert.strictEqual(await toolbar.quickFilter.count(), 1, 'the quick filter')
    assert.true(await toolbar.hasButton('Export CSV'), 'the export block')
    assert.deepEqual(await toolbar.densities(), ['Compact', 'Normal', 'Comfortable'])
    await toolbar.setDensity('Compact')
    assert.dom('.lt-grid').hasAttribute('data-lt-density', 'compact')
    assert.strictEqual(await toolbar.density(), 'Compact')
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
    const findBar = new FindBarHarness(ember())
    assert.strictEqual(await findBar.count(), 1)
    await findBar.find('lima')
    assert.strictEqual(await findBar.matchCount(), '1 of 5')
    await findBar.pressEnter()
    assert.strictEqual(await findBar.matchCount(), '2 of 5')
    await findBar.previous()
    await findBar.previous()
    assert.strictEqual(await findBar.matchCount(), '5 of 5')
    await findBar.next()
    assert.strictEqual(await findBar.matchCount(), '1 of 5', 'next wraps')
    assert.deepEqual(await findBar.buttonNames(), ['Previous match', 'Next match'])
    await a11yAuditChecked()
  })
})
