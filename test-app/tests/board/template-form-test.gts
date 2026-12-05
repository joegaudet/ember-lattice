// LatticeBoard in the template form (ADR 0028, FR-10): `<b.Lane>` declares a lane and `<b.Card>`
// gives the content of each card. The board makes the same DOM as with `@lanes` and
// `@laneLabel`, and no render writes tracked state that it has read.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { tracked } from '@glimmer/tracking'
import {
  find,
  findAll,
  render,
  resetOnerror,
  settled,
  setupOnerror,
  triggerEvent,
} from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { LatticeBoard } from '@ember-lattice/ember'
import { BoardHarness, ListHarness } from '@ember-lattice/test-support'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'
import {
  DeclaredIssueBoard,
  EngineIssueBoard,
  IssueBoard,
  IssueCard,
  makeIssues,
  statusOf,
} from 'test-app/board/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

install(QUnit)

/** Collects the backtracking errors of the development build. */
function watchErrors() {
  const errors: string[] = []
  const onError = (event: ErrorEvent) => errors.push(event.message)
  window.addEventListener('error', onError)
  return { errors, stop: () => window.removeEventListener('error', onError) }
}

/** The markup of a board, with no comments, no space between tags and no generated IDs. */
const markup = (selector: string) =>
  find(selector)!
    .innerHTML.replace(/<!--.*?-->/g, '')
    .replace(/>\s+</g, '><')
    .replace(/ember\d+/g, 'ember')

module('Board | template form', function (hooks) {
  setupRenderingTest(hooks)

  hooks.afterEach(() => resetOnerror())

  test('the declarations make the same DOM as @lanes and @laneLabel', async function (assert) {
    const engine = new IssueBoard(makeIssues(2))
    const declared = new IssueBoard(makeIssues(2))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <div class="engine"><EngineIssueBoard @data={{engine}} @label="Engine" /></div>
        <div class="declared"><DeclaredIssueBoard @data={{declared}} @label="Declared" /></div>
      </template>,
    )
    assert.strictEqual(
      find('.declared')!.firstElementChild?.className,
      'lt-board',
      'the declarations render no element',
    )
    assert.strictEqual(findAll('.declared .lt-board-lane').length, 3)
    assert.strictEqual(markup('.declared .lt-board'), markup('.engine .lt-board'))
    await a11yAuditChecked()
  })

  test('a keyboard move to Done: the live region and the lanes use the @label of each lane', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <DeclaredIssueBoard @data={{data}} @label="Issues" />
      </template>,
    )
    const board = BoardHarness.named(ember(), 'Issues')
    assert.deepEqual(await board.lanes(), ['todo', 'doing', 'done'])
    for (const label of ['To do', 'Doing', 'Done']) {
      await assert.harness(ListHarness.named(ember(), label, 'listbox')).isPresent()
    }
    assert.strictEqual(await board.laneTitle('done'), 'Done 2')

    await board.keyboardMove('todo-0', [' ', 'ArrowRight', 'ArrowRight', ' '])
    assert.deepEqual(data.calls.at(-1), {
      id: 'todo-0',
      toLane: 'done',
      toIndex: 0,
      fromLane: 'todo',
    })
    assert.strictEqual(await board.announcement(), 'Dropped To do 0 in Done, position 1 of 3.')
    assert.deepEqual(await board.cardsIn('done'), ['todo-0', 'done-0', 'done-1'])
    await a11yAuditChecked()
  })

  test('a <:header> block replaces the label and the count in the lane title', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <LatticeBoard
          @items={{data.issues}}
          @label="Issues"
          @laneOf={{statusOf}}
          @onMove={{data.move}}
          @estimateSize={{40}}
          as |b|
        >
          <b.Lane @key="todo" @label="To do" />
          <b.Lane @key="done" @label="Done">
            <:header as |lane|>
              <span class="custom-title">{{lane.label}} ({{lane.count}}, {{lane.key}})</span>
            </:header>
          </b.Lane>
          <b.Card as |issue|><IssueCard @issue={{issue}} /></b.Card>
        </LatticeBoard>
      </template>,
    )
    const board = BoardHarness.named(ember(), 'Issues')
    assert.strictEqual(await board.laneTitle('done'), 'Done (2, done)')
    assert.strictEqual(await board.laneTitle('todo'), 'To do 2', 'a lane with no block')
    const title = find('.lt-board-lane[data-lane="done"] .lt-board-lane-title')!
    assert.strictEqual(title.getAttribute('role'), 'heading', 'the title stays a heading')
    assert.strictEqual(
      find('.lt-board-lane[data-lane="done"]')!.getAttribute('aria-labelledby'),
      title.id,
    )
    assert.dom('.custom-title', title).exists({ count: 1 })
    assert.dom('.lt-board-lane-count', title).doesNotExist()
    await assert.harness(ListHarness.named(ember(), 'Done', 'listbox')).isPresent()
    assert.dom('.custom-title').exists({ count: 1 }, 'the block renders only in its lane')

    await board.keyboardMove('todo-0', [' ', 'ArrowRight', ' '])
    assert.strictEqual(await board.laneTitle('done'), 'Done (3, done)')
    assert.true((await board.announcement()).startsWith('Dropped To do 0 in Done'))
    await a11yAuditChecked()
  })

  test('a lane in an {{#if}} takes its template place, with no backtracking error', async function (assert) {
    class Model {
      @tracked showDoing = false
    }
    const model = new Model()
    const data = new IssueBoard(makeIssues(1))
    const watch = watchErrors()
    try {
      await render(
        <template>
          <ListStyles />
          <BoardStyles />
          <LatticeBoard
            @items={{data.issues}}
            @label="Issues"
            @laneOf={{statusOf}}
            @estimateSize={{40}}
            as |b|
          >
            <b.Lane @key="todo" @label="To do" />
            {{#if model.showDoing}}
              <b.Lane @key="doing" @label="Doing" />
            {{/if}}
            <b.Lane @key="done" @label="Done" />
            <b.Card as |issue|><IssueCard @issue={{issue}} /></b.Card>
          </LatticeBoard>
        </template>,
      )
      const board = BoardHarness.named(ember(), 'Issues')
      assert.deepEqual(await board.lanes(), ['todo', 'done'])
      model.showDoing = true
      await settled()
      assert.deepEqual(await board.lanes(), ['todo', 'doing', 'done'], 'the template order')
      assert.deepEqual(await board.cardsIn('doing'), ['doing-0'])
      model.showDoing = false
      await settled()
      assert.deepEqual(
        await board.lanes(),
        ['todo', 'done'],
        'a removed declaration removes its lane',
      )
    } finally {
      watch.stop()
    }
    assert.deepEqual(watch.errors, [], 'no backtracking error')
    await a11yAuditChecked()
  })

  test('the drag preview shows the <b.Card> block of the dragged item', async function (assert) {
    const data = new IssueBoard(makeIssues(2))
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <DeclaredIssueBoard @data={{data}} @label="Issues" />
      </template>,
    )
    const card = '.lt-list-item[data-item-id="todo-1"]'
    const box = find(card)!.getBoundingClientRect()
    const at = { clientX: box.left + box.width / 2, clientY: box.top + box.height / 2 }
    await triggerEvent(card, 'pointerdown', { pointerId: 1, button: 0, ...at })
    await triggerEvent(document, 'pointermove', { pointerId: 1, ...at, clientY: at.clientY + 10 })
    assert.dom('.lt-board-drag-preview').hasText('To do 1')
    await triggerEvent(document, 'pointerup', { pointerId: 1, ...at })
    assert.dom('.lt-board-drag-preview').doesNotExist()
    await a11yAuditChecked()
  })

  test('two lanes with one key fail with a clear message', async function (assert) {
    assert.expect(1)
    const data = new IssueBoard(makeIssues(1))
    setupOnerror(error => {
      assert.true(
        String((error as Error).message).includes('two lanes have the key "todo"'),
        'the message names the key',
      )
    })
    await render(
      <template>
        <LatticeBoard @items={{data.issues}} @label="Issues" @laneOf={{statusOf}} as |b|>
          <b.Lane @key="todo" @label="To do" />
          <b.Lane @key="todo" @label="Again" />
        </LatticeBoard>
      </template>,
    )
  })
})
