// LatticeBoard: the DOM of docs/prd/2026-12-01-m3-list-board-contract/index.html, section 2.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render } from '@ember/test-helpers'
import { LatticeBoard } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'
import {
  IssueBoard,
  IssueCard,
  STATUSES,
  issueId,
  makeIssues,
  statusLabel,
  statusOf,
} from 'test-app/board/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

module('Board | render', function (hooks) {
  setupRenderingTest(hooks)

  test('lanes are labelled groups that hold a listbox, with a title and a count', async function (assert) {
    const data = new IssueBoard([...makeIssues(3, ['todo']), ...makeIssues(1, ['done'])])
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <LatticeBoard
          @items={{data.issues}}
          @label="Issues by status"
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
    assert.dom('.lt-board').hasAttribute('role', 'region').hasAria('label', 'Issues by status')
    const lanes = findAll('.lt-board-lane')
    assert.deepEqual(
      lanes.map(lane => lane.getAttribute('data-lane')),
      ['todo', 'doing', 'done'],
      'one lane for each key, in order',
    )
    for (const lane of lanes) {
      assert.strictEqual(lane.getAttribute('role'), 'group')
      const title = lane.querySelector('.lt-board-lane-title')!
      assert.strictEqual(lane.getAttribute('aria-labelledby'), title.id, 'labelled by its title')
      assert.strictEqual(title.getAttribute('role'), 'heading', 'the title is a heading')
      assert.strictEqual(title.getAttribute('aria-level'), '3', 'at level 3 by default')
    }
    assert.dom('.lt-board-lane[data-lane="todo"] .lt-board-lane-title').hasText(/^\s*To do\s+3\s*$/)
    assert
      .dom('.lt-board-lane[data-lane="doing"] .lt-board-lane-title')
      .hasText(/^\s*Doing\s+0\s*$/)
    assert
      .dom('.lt-board-lane[data-lane="todo"] .lt-list')
      .hasAttribute('role', 'listbox')
      .hasAria('label', 'To do')
    assert.deepEqual(
      findAll('.lt-board-lane[data-lane="todo"] .lt-list-item').map(i =>
        i.getAttribute('data-item-id'),
      ),
      ['todo-0', 'todo-1', 'todo-2'],
    )
    assert.dom('.lt-board-lane[data-lane="done"] [role="option"]').hasText('Done 0')
    assert.dom('.lt-board-live').hasAttribute('aria-live', 'assertive').hasText('')
    assert.true(find('.lt-board-live')!.getBoundingClientRect().width <= 1, 'visually hidden')
    assert.dom('.lt-board-drag-preview').doesNotExist('no preview without a drag')
    await a11yAuditChecked()
  })

  test('@headingLevel sets the level of the lane titles, so the board can sit under an h1', async function (assert) {
    const data = new IssueBoard(makeIssues(2, ['todo']))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <h1>Issues</h1>
        <LatticeBoard
          @items={{data.issues}}
          @label="Issues by status"
          @getItemId={{issueId}}
          @lanes={{STATUSES}}
          @laneOf={{statusOf}}
          @laneLabel={{statusLabel}}
          @estimateSize={{40}}
          @headingLevel={{2}}
          as |issue|
        >
          <IssueCard @issue={{issue}} />
        </LatticeBoard>
      </template>,
    )
    for (const title of findAll('.lt-board-lane-title')) {
      assert.strictEqual(title.getAttribute('role'), 'heading')
      assert.strictEqual(title.getAttribute('aria-level'), '2')
    }
    await a11yAuditChecked()
  })
})
