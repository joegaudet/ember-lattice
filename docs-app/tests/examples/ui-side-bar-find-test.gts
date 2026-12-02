import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { FindBarHarness, GridHarness, SideBarHarness } from '@ember-lattice/test-support'
import SideBarFind from 'docs-app/examples/ui-side-bar-find'

/** Polls an async check: `waitUntil` of test-helpers does not await its callback. */
async function eventually(check: () => Promise<boolean>, ms = 3000): Promise<void> {
  const end = Date.now() + ms
  while (!(await check())) {
    if (Date.now() > end) throw new Error('the check did not pass in time')
    await new Promise(resolve => setTimeout(resolve, 10))
  }
}

module('Example | ui-side-bar-find', function (hooks) {
  setupRenderingTest(hooks)

  test('the side bar opens the columns panel beside the grid', async function (assert) {
    await render(<template><SideBarFind /></template>)
    const sideBar = new SideBarHarness(ember())
    assert.deepEqual(await sideBar.tabs(), ['Columns', 'Filters'])
    const grid = await GridHarness.named(ember(), 'Orders').self.boundingBox()
    const side = await sideBar.self.boundingBox()
    assert.true(side.x >= grid.x + grid.width - 1, 'the side bar is beside the grid')
    await sideBar.toggle('Columns')
    assert.strictEqual(await sideBar.columns().count(), 1, 'the columns tree')
    const panel = sideBar.columns()
    await panel.item('Region').press('G', { altKey: true })
    assert.deepEqual(await panel.zone('Row groups').columns(), ['Region'])
    await a11yAuditChecked()
  })

  test('find marks the matches, and Enter goes to the next one', async function (assert) {
    await render(<template><SideBarFind /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    const findBar = new FindBarHarness(ember())
    await findBar.find('Grace')
    assert.strictEqual(await findBar.matchCount(), '1 of 25')
    // The order with ID 2 is data row 1.
    await eventually(async () => (await grid.cell(1, 'customer').count()) === 1)
    assert.strictEqual(await grid.cell(1, 'customer').findMatch(), 'current')
    await findBar.pressEnter()
    assert.strictEqual(await findBar.matchCount(), '2 of 25')
    await a11yAuditChecked()
  })
})
