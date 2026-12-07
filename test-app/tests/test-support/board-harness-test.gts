// BoardHarness drives a real LatticeBoard. It reads only the DOM and the ARIA of
// docs/prd/2026-12-01-m3-list-board-contract/index.html, section 2.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { BoardHarness } from '@ember-lattice/test-support'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'
import {
  DeclaredIssueBoard,
  EngineIssueBoard,
  IssueBoard,
  makeIssues,
} from 'test-app/board/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

install(QUnit)

// The same tests run on a board in the engine form (`@lanes`, `@laneLabel`) and on a board in the
// template form (`<b.Lane>`, `<b.Card>`): the harness reads the same DOM.
for (const [form, Board] of [
  ['engine form', EngineIssueBoard],
  ['template form', DeclaredIssueBoard],
] as const) {
  module(`Test support | BoardHarness | ${form}`, function (hooks) {
    setupRenderingTest(hooks)

    test('reads the lanes and the cards; moves a card by pointer and by keyboard', async function (assert) {
      const data = new IssueBoard(makeIssues(3))
      await render(
        <template>
          <ListStyles />
          <BoardStyles />
          <Board @data={{data}} @label="Issues" />
        </template>,
      )
      await assert.harness(BoardHarness.named(ember(), 'Issues')).isPresent()
      await assert.harness(BoardHarness.named(ember(), 'Other')).isAbsent()
      const board = BoardHarness.named(ember(), 'Issues')
      assert.deepEqual(await board.lanes(), ['todo', 'doing', 'done'])
      assert.deepEqual(await board.cardsIn('todo'), ['todo-0', 'todo-1', 'todo-2'])
      const doing = await board.lane('doing')
      assert.strictEqual(await doing.itemCount(), 3, 'lane() gives the ListHarness of the lane')

      await board.drag('todo-0', 'doing', 1)
      assert.deepEqual(data.calls.at(-1), {
        id: 'todo-0',
        toLane: 'doing',
        toIndex: 1,
        fromLane: 'todo',
      })
      assert.deepEqual(await board.cardsIn('doing'), ['doing-0', 'todo-0', 'doing-1', 'doing-2'])
      assert.strictEqual(await board.announcement(), 'Dropped To do 0 in Doing, position 2 of 4.')

      await board.drag('todo-1', 'todo', 1)
      assert.deepEqual(await board.cardsIn('todo'), ['todo-2', 'todo-1'], 'a drag down in a lane')

      await board.keyboardMove('done-0', [' ', 'ArrowDown', 'ArrowLeft', ' '])
      assert.deepEqual(data.calls.at(-1)?.toLane, 'doing')
      assert.true((await board.cardsIn('doing')).includes('done-0'))
      assert.true((await board.announcement()).startsWith('Dropped Done 0 in Doing'))
      await a11yAuditChecked()
    })

    test('press, focusedCard, pickedUpCard and cardIndex follow a keyboard move', async function () {
      const data = new IssueBoard(makeIssues(3))
      await render(
        <template>
          <ListStyles />
          <BoardStyles />
          <Board @data={{data}} @label="Issues" />
        </template>,
      )
      const board = BoardHarness.named(ember(), 'Issues')
      await board.focusedCard.should.be.null()
      await board.pickedUpCard.should.be.null()
      await board.isDragging.should.be.false()
      await board.liveRegion().should.eql({ live: 'assertive', hidden: true })
      await board.cardIndex('todo-1').should.equal(1)
      await board.keyboardMove('todo-0', [' '])
      await board.pickedUpCard.should.equal('todo-0')
      await board.press('ArrowDown')
      await board.focusedCard.should.equal('todo-0')
      await board.cardIndex('todo-0').should.equal(1)
      await board.press('Escape')
      await board.pickedUpCard.should.be.null()
      await board.cardIndex('todo-0').should.equal(0)
      await a11yAuditChecked()
    })

    test('markup, isFirstInParent, laneHeading and a started drag with its preview', async function () {
      const data = new IssueBoard(makeIssues(2))
      await render(
        <template>
          <ListStyles />
          <BoardStyles />
          <div><Board @data={{data}} @label="Issues" /></div>
        </template>,
      )
      const board = BoardHarness.named(ember(), 'Issues')
      await board.isFirstInParent().should.be.true()
      await board.markup().should.include('data-lane="todo"')
      await board.markup().should.not.match(/<!--|ember\d/)
      await board.laneHeading('done').should.eql({ role: 'heading', labelsLane: true })
      await board.dragPreview().should.be.null()
      await board.startDrag('todo-1')
      await board.dragPreview().should.equal('To do 1')
      await board.endDrag()
      await board.dragPreview().should.be.null()
      await a11yAuditChecked()
    })

    test('laneTitle reads the heading of a lane, with its count', async function (assert) {
      const data = new IssueBoard(makeIssues(2))
      await render(
        <template>
          <ListStyles />
          <BoardStyles />
          <Board @data={{data}} @label="Issues" />
        </template>,
      )
      const board = BoardHarness.named(ember(), 'Issues')
      assert.strictEqual(await board.laneTitle('todo'), 'To do 2')
      await board.keyboardMove('todo-0', [' ', 'ArrowRight', ' '])
      assert.strictEqual(await board.laneTitle('todo'), 'To do 1')
      assert.strictEqual(await board.laneTitle('doing'), 'Doing 3')
      await assert.rejects(board.laneTitle('nope'), /no lane "nope"/)
      await a11yAuditChecked()
    })
  })
}
