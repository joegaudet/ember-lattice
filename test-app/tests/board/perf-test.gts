// LatticeBoard: a performance check, not a gate. 10 lanes x 10k cards, one pointer drag from the
// first lane to the last lane. The times go to the browser log.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, triggerEvent } from '@ember/test-helpers'
import { LatticeBoard } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import BoardStyles from 'test-app/board/board-styles'
import { IssueBoard, IssueCard, issueId } from 'test-app/board/fixtures'
import type { Issue } from 'test-app/board/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const LANES = Array.from({ length: 10 }, (_, i) => `l${i}`)
const PER_LANE = 10_000
const laneOf = (issue: Issue<string>) => issue.status
const laneLabel = (lane: string) => `Lane ${lane.slice(1)}`
const issues: Issue<string>[] = LANES.flatMap(lane =>
  Array.from({ length: PER_LANE }, (_, i) => ({
    id: `${lane}-${i}`,
    title: `Card ${lane}-${i}`,
    status: lane,
  })),
)

const at = (selector: string, dy = 0) => {
  const box = find(selector)!.getBoundingClientRect()
  return { pointerId: 1, button: 0, clientX: box.left + box.width / 2, clientY: box.top + 2 + dy }
}

module('Board | performance', function (hooks) {
  setupRenderingTest(hooks)

  test('10 lanes x 10k cards: one drag', async function (assert) {
    const data = new IssueBoard<string>(issues)
    let start = performance.now()
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <div style="inline-size: 2200px">
          <LatticeBoard
            @items={{data.issues}}
            @label="Issues"
            @getItemId={{issueId}}
            @lanes={{LANES}}
            @laneOf={{laneOf}}
            @laneLabel={{laneLabel}}
            @onMove={{data.move}}
            @estimateSize={{40}}
            as |issue|
          >
            <IssueCard @issue={{issue}} />
          </LatticeBoard>
        </div>
      </template>,
    )
    const renderMs = performance.now() - start
    const source = '.lt-list-item[data-item-id="l0-0"]'
    const target = '.lt-board-lane[data-lane="l9"] .lt-list-item[data-item-id="l9-2"]'
    start = performance.now()
    await triggerEvent(source, 'pointerdown', at(source, 10))
    await triggerEvent(document, 'pointermove', at(source, 20))
    const moveStart = performance.now()
    await triggerEvent(document, 'pointermove', at(target))
    const moveMs = performance.now() - moveStart
    const dropStart = performance.now()
    await triggerEvent(document, 'pointerup', at(target))
    void document.body.offsetHeight
    const dropMs = performance.now() - dropStart
    const dragMs = performance.now() - start
    const result = {
      renderMs: Math.round(renderMs),
      dragMs: Math.round(dragMs),
      moveMs: Math.round(moveMs),
      dropMs: Math.round(dropMs),
    }
    console.log(`Board perf ${JSON.stringify(result)}`)
    assert.deepEqual(data.calls, [{ id: 'l0-0', toLane: 'l9', toIndex: 2, fromLane: 'l0' }])
    assert.dom('.lt-board-lane[data-lane="l9"] .lt-board-lane-title').hasText(/10001/)
    assert.true(result.dragMs > 0, `one drag: ${result.dragMs} ms (${JSON.stringify(result)})`)
    await a11yAuditChecked()
  })

  // The template form renders the block of the board again in each rendered card: one call for
  // each declaration. This test gives the cost of that next to the engine form.
  test('the template form: 10 lanes x 10k cards, one drag', async function (assert) {
    const data = new IssueBoard<string>(issues)
    let start = performance.now()
    await render(
      <template>
        <ListStyles />
        <BoardStyles />
        <div style="inline-size: 2200px">
          <LatticeBoard
            @items={{data.issues}}
            @label="Issues"
            @laneOf={{laneOf}}
            @onMove={{data.move}}
            @estimateSize={{40}}
            as |b|
          >
            {{#each LANES as |lane|}}
              <b.Lane @key={{lane}} @label={{laneLabel lane}} />
            {{/each}}
            <b.Card as |issue|><IssueCard @issue={{issue}} /></b.Card>
          </LatticeBoard>
        </div>
      </template>,
    )
    const renderMs = performance.now() - start
    const source = '.lt-list-item[data-item-id="l0-0"]'
    const target = '.lt-board-lane[data-lane="l9"] .lt-list-item[data-item-id="l9-2"]'
    start = performance.now()
    await triggerEvent(source, 'pointerdown', at(source, 10))
    await triggerEvent(document, 'pointermove', at(source, 20))
    await triggerEvent(document, 'pointermove', at(target))
    await triggerEvent(document, 'pointerup', at(target))
    void document.body.offsetHeight
    const result = { renderMs: Math.round(renderMs), dragMs: Math.round(performance.now() - start) }
    console.log(`Board perf, template form ${JSON.stringify(result)}`)
    assert.deepEqual(data.calls, [{ id: 'l0-0', toLane: 'l9', toIndex: 2, fromLane: 'l0' }])
    assert.dom('.lt-board-lane[data-lane="l9"] .lt-board-lane-title').hasText(/10001/)
    assert.true(result.dragMs > 0, `one drag: ${result.dragMs} ms (${JSON.stringify(result)})`)
    await a11yAuditChecked()
  })
})
