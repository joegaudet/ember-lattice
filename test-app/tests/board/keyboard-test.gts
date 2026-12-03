// LatticeBoard: keyboard moves (the APG drag-and-drop advice). Space picks up, the arrows move,
// Space drops, Escape cancels, and each step is announced in `.lt-board-live`.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  find,
  findAll,
  focus,
  render,
  settled,
  scrollTo,
  triggerEvent,
  triggerKeyEvent,
  waitUntil,
} from '@ember/test-helpers'
import { LatticeBoard } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'
import type { TOC } from '@ember/component/template-only'
import {
  IssueBoard,
  IssueCard,
  STATUSES,
  issueId,
  makeIssues,
  statusLabel,
  statusOf,
} from 'test-app/board/fixtures'
import type { Issue } from 'test-app/board/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const card = (id: string) => `.lt-list-item[data-item-id="${id}"]`
const laneIds = (lane: string) =>
  findAll(`.lt-board-lane[data-lane="${lane}"] .lt-list-item`)
    .sort((a, b) => Number(a.getAttribute('data-index')) - Number(b.getAttribute('data-index')))
    .map(item => item.getAttribute('data-item-id'))
const live = () => find('.lt-board-live')!.textContent!.trim()
const press = (key: string) => triggerKeyEvent(document.activeElement!, 'keydown', key)
const focusedId = () => document.activeElement?.getAttribute('data-item-id')

/** A board with text and a button before it, for a move out of the board. */
const Board: TOC<{ Args: { data: IssueBoard; cardLabel?: (issue: Issue) => string } }> = <template>
  <ListStyles />
  <BoardStyles />
  <p class="outside-text">Some text</p>
  <button type="button" class="outside-button">Outside</button>
  <LatticeBoard
    @items={{@data.issues}}
    @label="Issues"
    @getItemId={{issueId}}
    @lanes={{STATUSES}}
    @laneOf={{statusOf}}
    @laneLabel={{statusLabel}}
    @onMove={{@data.move}}
    @cardLabel={{@cardLabel}}
    @estimateSize={{40}}
    as |issue|
  >
    <IssueCard @issue={{issue}} />
  </LatticeBoard>
</template>

module('Board | keyboard', function (hooks) {
  setupRenderingTest(hooks)

  test('Space picks up, ArrowDown moves in the lane, Space drops and calls @onMove', async function (assert) {
    const data = new IssueBoard(makeIssues(3))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <LatticeBoard
          @items={{data.issues}}
          @label="Issues"
          @getItemId={{issueId}}
          @lanes={{STATUSES}}
          @laneOf={{statusOf}}
          @laneLabel={{statusLabel}}
          @onMove={{data.move}}
          @estimateSize={{40}}
          as |issue|
        >
          <IssueCard @issue={{issue}} />
        </LatticeBoard>
      </template>,
    )
    await focus(card('todo-0'))
    await press(' ')
    assert.strictEqual(live(), 'Picked up To do 0. Use the arrow keys to move it.')
    assert.dom(card('todo-0')).hasAttribute('data-picked-up')
    assert.dom(card('todo-0')).hasAria('selected', 'false', 'Space does not select')

    await press('ArrowDown')
    assert.deepEqual(laneIds('todo'), ['todo-1', 'todo-0', 'todo-2'], 'the card moves down')
    assert.strictEqual(focusedId(), 'todo-0', 'the card keeps the focus')
    assert.strictEqual(live(), 'To do 0: To do, position 2 of 3.')
    assert.deepEqual(data.calls, [], 'no call before the drop')

    await press(' ')
    assert.deepEqual(data.calls, [{ id: 'todo-0', toLane: 'todo', toIndex: 1, fromLane: 'todo' }])
    assert.deepEqual(laneIds('todo'), ['todo-1', 'todo-0', 'todo-2'])
    assert.dom(card('todo-0')).doesNotHaveAttribute('data-picked-up')
    assert.strictEqual(live(), 'Dropped To do 0 in To do, position 2 of 3.')
    await a11yAuditChecked()
  })

  test('ArrowRight and ArrowLeft move to the next and the previous lane; Escape cancels', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <LatticeBoard
          @items={{data.issues}}
          @label="Issues"
          @getItemId={{issueId}}
          @lanes={{STATUSES}}
          @laneOf={{statusOf}}
          @laneLabel={{statusLabel}}
          @onMove={{data.move}}
          @estimateSize={{40}}
          as |issue|
        >
          <IssueCard @issue={{issue}} />
        </LatticeBoard>
      </template>,
    )
    await focus(card('todo-1'))
    await press(' ')
    await press('ArrowRight')
    await waitUntil(() => focusedId() === 'todo-1')
    assert.deepEqual(laneIds('todo'), ['todo-0'])
    assert.deepEqual(laneIds('doing'), ['doing-0', 'todo-1', 'doing-1'], 'same height in the lane')
    assert.dom('.lt-board-lane[data-lane="doing"] .lt-board-lane-title').hasText(/Doing\s*3/)
    assert.strictEqual(live(), 'To do 1: Doing, position 2 of 3.')
    await press('ArrowRight')
    await waitUntil(() => focusedId() === 'todo-1')
    assert.true(laneIds('done').includes('todo-1'))
    await press('ArrowRight')
    assert.true(laneIds('done').includes('todo-1'), 'no lane after the last')
    await press('ArrowLeft')
    await waitUntil(() => focusedId() === 'todo-1')
    assert.true(laneIds('doing').includes('todo-1'))

    await press('Escape')
    await waitUntil(() => focusedId() === 'todo-1')
    assert.deepEqual(laneIds('todo'), ['todo-0', 'todo-1'], 'the card goes back')
    assert.deepEqual(laneIds('doing'), ['doing-0', 'doing-1'])
    assert.deepEqual(data.calls, [], 'no call')
    assert.strictEqual(live(), 'Move canceled. To do 1 is back in To do, position 2 of 2.')
    await a11yAuditChecked()
  })

  test('in RTL, ArrowLeft moves to the next lane', async function (assert) {
    const data = new IssueBoard(makeIssues(1))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <div dir="rtl">
          <LatticeBoard
            @items={{data.issues}}
            @label="Issues"
            @getItemId={{issueId}}
            @lanes={{STATUSES}}
            @laneOf={{statusOf}}
            @laneLabel={{statusLabel}}
            @onMove={{data.move}}
            @estimateSize={{40}}
            as |issue|
          >
            <IssueCard @issue={{issue}} />
          </LatticeBoard>
        </div>
      </template>,
    )
    await focus(card('todo-0'))
    await press(' ')
    await press('ArrowLeft')
    await waitUntil(() => focusedId() === 'todo-0')
    assert.true(laneIds('doing').includes('todo-0'), 'ArrowLeft goes to the next lane')
    await press('ArrowRight')
    await waitUntil(() => focusedId() === 'todo-0')
    assert.true(laneIds('todo').includes('todo-0'), 'ArrowRight goes back')
    await press('Escape')
    await a11yAuditChecked()
  })

  test('a move to a scrolled lane puts the card in the view of that lane', async function (assert) {
    const data = new IssueBoard([...makeIssues(1, ['todo']), ...makeIssues(200, ['doing'])])
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <LatticeBoard
          @items={{data.issues}}
          @label="Issues"
          @getItemId={{issueId}}
          @lanes={{STATUSES}}
          @laneOf={{statusOf}}
          @laneLabel={{statusLabel}}
          @onMove={{data.move}}
          @estimateSize={{40}}
          as |issue|
        >
          <IssueCard @issue={{issue}} />
        </LatticeBoard>
      </template>,
    )
    await scrollTo('.lt-board-lane[data-lane="doing"] .lt-list-scroller', 0, 4000)
    await focus(card('todo-0'))
    await press(' ')
    await press('ArrowRight')
    await waitUntil(() => focusedId() === 'todo-0')
    const index = Number(find(card('todo-0'))!.getAttribute('data-index'))
    assert.true(index >= 90 && index <= 110, `the card is near the view (index ${index})`)
    await press(' ')
    assert.deepEqual(data.calls, [
      { id: 'todo-0', toLane: 'doing', toIndex: index, fromLane: 'todo' },
    ])
    await a11yAuditChecked()
  })

  test('a focus move out of the board (Tab) cancels a keyboard move', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(<template><Board @data={{data}} /></template>)
    await focus(card('todo-0'))
    await press(' ')
    await press('ArrowRight')
    await waitUntil(() => focusedId() === 'todo-0')
    await focus('.outside-button')
    assert.deepEqual(laneIds('todo'), ['todo-0', 'todo-1'], 'the card goes back')
    assert.dom(card('todo-0')).doesNotHaveAttribute('data-picked-up')
    assert.strictEqual(live(), 'Move canceled. To do 0 is back in To do, position 1 of 2.')
    assert.dom('.outside-button').isFocused('the card does not take the focus back')
    assert.deepEqual(data.calls, [], 'no call')
    await a11yAuditChecked()
  })

  test('a click out of the board cancels a keyboard move', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(<template><Board @data={{data}} /></template>)
    await focus(card('todo-0'))
    await press(' ')
    await press('ArrowDown')
    await click('.outside-button')
    assert.deepEqual(laneIds('todo'), ['todo-0', 'todo-1'], 'the card goes back')
    assert.strictEqual(live(), 'Move canceled. To do 0 is back in To do, position 1 of 2.')

    // A press on text that cannot have the focus. (`click` sends no `pointerdown`.)
    await focus(card('todo-0'))
    await press(' ')
    await press('ArrowDown')
    await triggerEvent('.outside-text', 'pointerdown', { pointerId: 1, button: 0 })
    assert.deepEqual(
      laneIds('todo'),
      ['todo-0', 'todo-1'],
      'the card goes back after a click on text',
    )
    assert.strictEqual(live(), 'Move canceled. To do 0 is back in To do, position 1 of 2.')
    assert.deepEqual(data.calls, [], 'no call')
    await a11yAuditChecked()
  })

  test('a move cancels when the lane renders again without the card', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(<template><Board @data={{data}} /></template>)
    await focus(card('todo-0'))
    await press(' ')
    data.issues = data.issues.filter(issue => issue.id !== 'todo-0')
    await settled()
    assert.deepEqual(laneIds('todo'), ['todo-1'])
    assert.strictEqual(live(), 'Move canceled. To do 0 is not on the board.')
    // The board does not keep the old card: Space on another card picks it up.
    await focus(card('todo-1'))
    await press(' ')
    assert.strictEqual(live(), 'Picked up To do 1. Use the arrow keys to move it.')
    await press('Escape')
    await a11yAuditChecked()
  })

  test('a move in the board, and a move to another lane, do not cancel', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(<template><Board @data={{data}} /></template>)
    await focus(card('todo-0'))
    await press(' ')
    await press('ArrowRight')
    await settled()
    await waitUntil(() => focusedId() === 'todo-0')
    await press('ArrowDown')
    await settled()
    assert.dom(card('todo-0')).hasAttribute('data-picked-up')
    await press(' ')
    assert.deepEqual(data.calls, [{ id: 'todo-0', toLane: 'doing', toIndex: 1, fromLane: 'todo' }])
    await a11yAuditChecked()
  })

  test('@cardLabel gives the card name in the announcements', async function (assert) {
    const data = new IssueBoard(makeIssues(1))
    const cardLabel = (issue: Issue) => `Issue ${issue.id}`
    await render(<template><Board @data={{data}} @cardLabel={{cardLabel}} /></template>)
    await focus(card('todo-0'))
    await press(' ')
    assert.strictEqual(live(), 'Picked up Issue todo-0. Use the arrow keys to move it.')
    await press('ArrowRight')
    assert.strictEqual(live(), 'Issue todo-0: Doing, position 1 of 2.')
    await press('Escape')
    assert.strictEqual(live(), 'Move canceled. Issue todo-0 is back in To do, position 1 of 1.')
    await a11yAuditChecked()
  })
})
