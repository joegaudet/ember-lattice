// LatticeList: a performance check, not a gate. 100k variable-height items, 50 viewport jumps.
// The median time of 5 runs goes to the browser log.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, rerender, scrollTo } from '@ember/test-helpers'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageCard, makeMessages, messageId } from 'test-app/list/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const RUNS = 5
const JUMPS = 50
const median = (values: number[]) =>
  [...values].sort((a, b) => a - b)[Math.floor(values.length / 2)]!

module('List | performance', function (hooks) {
  setupRenderingTest(hooks)

  test('100k variable-height items: 50 viewport jumps', async function (assert) {
    const items = makeMessages(100_000)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @getItemId={{messageId}}
          @estimateSize={{64}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    const scroller = find('.lt-list-scroller') as HTMLElement
    const step = scroller.clientHeight
    const times: number[] = []
    for (let run = 0; run < RUNS; run++) {
      await scrollTo(scroller, 0, 0)
      const start = performance.now()
      for (let jump = 1; jump <= JUMPS; jump++) {
        scroller.scrollTop = jump * step
        scroller.dispatchEvent(new Event('scroll'))
        await rerender()
        // Force the layout, so the time includes it.
        void document.body.offsetHeight
      }
      times.push(performance.now() - start)
    }
    const result = { medianMs: Math.round(median(times) * 10) / 10, runs: times.map(Math.round) }
    console.log(`List perf ${JSON.stringify(result)}`)
    assert.dom('.lt-list-item').exists('items render')
    assert.true(result.medianMs > 0, `median ${result.medianMs} ms for ${JUMPS} jumps`)
    await a11yAuditChecked()
  })
})
