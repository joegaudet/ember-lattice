import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { BoardHarness } from '@ember-lattice/test-support'
import SurfacesBoardEngine from 'docs-app/examples/surfaces-board-engine'

module('Example | surfaces-board-engine', function (hooks) {
  setupRenderingTest(hooks)

  test('lanes from @lanes and @laneLabel; the pointer moves a card to the next lane', async function (assert) {
    await render(<template><SurfacesBoardEngine /></template>)
    const board = BoardHarness.named(ember(), 'Orders, engine form')
    await assert.harness(board).isPresent()
    // The lanes come from `@lanes`, and the titles from `@laneLabel`.
    assert.deepEqual(await board.lanes(), ['new', 'packed', 'shipped'])
    assert.strictEqual(await board.laneTitle('new'), 'New 2')

    await board.drag('1', 'packed', 0)
    assert.deepEqual(await board.cardsIn('packed'), ['1', '2', '5'])
    assert.strictEqual(await board.announcement(), 'Dropped Order 1 in Packed, position 1 of 3.')
    await a11yAuditChecked()
  })
})
