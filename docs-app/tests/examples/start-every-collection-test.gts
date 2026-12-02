import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, role } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { BoardHarness, GridHarness, ListHarness } from '@ember-lattice/test-support'
import EveryCollection from 'docs-app/examples/start-every-collection'

// The view switch is a single ToggleGroup: each item has the radio role.
const show = (view: string) => createQuery(ember(), [], role('radio', { name: view })).click()

module('Example | start-every-collection', function (hooks) {
  setupRenderingTest(hooks)

  test('one data set shows as a table, a list and a board', async function (assert) {
    await render(<template><EveryCollection /></template>)
    const grid = GridHarness.named(ember(), 'Orders')
    assert.strictEqual(await grid.rowCount(), 24)
    await assert.harness(grid.cell(0, 'status')).readsAs('New')

    await show('List')
    await assert.harness(grid).isAbsent()
    const list = ListHarness.named(ember(), 'Orders', 'list')
    await assert.harness(list).isPresent()
    await assert.harness(list.item('1')).readsAs(/Order\s+1:\s+Ada Lovelace/)
    await a11yAuditChecked()

    await show('Board')
    const board = BoardHarness.named(ember(), 'Orders by status')
    assert.strictEqual((await board.lanes()).length, 3)
    const newTitle = await board.laneTitle('new')
    assert.true(newTitle.includes('8'), newTitle)
    await a11yAuditChecked()
  })

  test('a move on the board changes the status in the table', async function (assert) {
    await render(<template><EveryCollection /></template>)
    await show('Board')
    const board = BoardHarness.named(ember(), 'Orders by status')
    await board.keyboardMove('1', [' ', 'ArrowRight', ' '])
    const packedTitle = await board.laneTitle('packed')
    assert.true(packedTitle.includes('9'), packedTitle)

    await show('Table')
    const grid = GridHarness.named(ember(), 'Orders')
    await assert.harness(grid).isPresent()
    await assert.harness(grid.cell(0, 'status')).readsAs('Packed')
    await a11yAuditChecked()
  })
})
