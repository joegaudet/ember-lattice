// Render test for the `VirtualScroll` modifier and `VirtualizerState` (packages/virtual).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { findAll, render, rerender, scrollTo } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import { VirtualizerState } from '@ember-lattice/virtual'
import VirtualList, { ROW_H, VIEW_H } from 'test-app/virtual/virtual-list'

const COUNT = 10_000
const OVERSCAN = 2
const indexes = () => findAll('[role="listitem"]').map(el => Number(el.getAttribute('data-index')))

module('Virtual | VirtualScroll modifier', function (hooks) {
  setupRenderingTest(hooks)

  test('renders only the visible range of 10k rows, and a scroll updates it', async function (assert) {
    let changes = 0
    const state = new VirtualizerState({
      count: COUNT,
      estimateSize: () => ROW_H,
      overscan: OVERSCAN,
      // Runs synchronously when the modifier attaches the element, during render.
      onChange: () => changes++,
    })
    await render(<template><VirtualList @state={{state}} /></template>)

    assert.true(changes > 0, 'onChange ran during the first render')
    const visible = VIEW_H / ROW_H
    assert.deepEqual(
      indexes(),
      Array.from({ length: visible + OVERSCAN }, (_, i) => i),
      'only the first rows and the overscan are in the DOM',
    )
    assert.dom('[role="list"]').hasStyle({ height: `${COUNT * ROW_H}px` })

    await scrollTo('.vl-scroller', 0, 5000 * ROW_H)
    const after = indexes()
    assert.strictEqual(after[0], 5000 - OVERSCAN, 'the range starts at the scrolled row')
    assert.strictEqual(after.length, visible + 2 * OVERSCAN, 'the range stays small')
    await a11yAudit()
  })

  test('detaches the scroll element when the modifier is destroyed', async function (assert) {
    class Ctx {
      @tracked show = true
    }
    const ctx = new Ctx()
    const state = new VirtualizerState({ count: COUNT, estimateSize: () => ROW_H })
    await render(
      <template>
        {{#if ctx.show}}
          <VirtualList @state={{state}} />
        {{/if}}
      </template>,
    )
    assert.true(state.virtualizer.scrollElement instanceof HTMLElement, 'attached')

    ctx.show = false
    await rerender()
    assert.strictEqual(state.virtualizer.scrollElement, null, 'detached')
    await a11yAudit()
  })
})
