import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { BoardHarness, ListHarness } from '@ember-lattice/test-support'
import SurfacesBoard from 'docs-app/examples/surfaces-board'

module('Example | surfaces-board', function (hooks) {
  setupRenderingTest(hooks)

  test('lanes from the declarations; the keyboard moves a card to the next lane', async function (assert) {
    await render(<template><SurfacesBoard /></template>)
    // `named` finds the board by its role (region) and its accessible name.
    const board = BoardHarness.named(ember(), 'Orders by status')
    await assert.harness(board).isPresent()
    // One lane for each `<b.Lane>`, in template order.
    assert.deepEqual(await board.lanes(), ['new', 'packed', 'shipped'])
    // The listbox of a lane has the `@label` of its declaration as its name.
    await assert.harness(ListHarness.named(ember(), 'Packed', 'listbox')).isPresent()
    // The `<:header>` block of the Shipped lane gives its title.
    assert.strictEqual(await board.laneTitle('shipped'), 'Shipped 4 orders')

    await board.keyboardMove('1', [' '])
    const live = await board.announcement()
    assert.true(live.startsWith('Picked up Order 1.'), live)
    await board.keyboardMove('1', ['ArrowRight', ' '])
    assert.true((await board.cardsIn('packed')).includes('1'))
    assert.false((await board.cardsIn('new')).includes('1'))
    assert.true((await board.announcement()).startsWith('Dropped Order 1 in Packed'))
    await a11yAuditChecked()
  })
})
