// LatticeGrid: a performance check, not a gate. 1M rows, 200 columns, 20 component columns,
// 50 viewport jumps. The median time of 5 runs goes to the browser log.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, rerender, scrollTo } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import type { LatticeColumnMeta } from '@ember-lattice/ember'
import GridStyles from 'test-app/grid/grid-styles'
import { BadgeCell } from 'test-app/grid/demo-grid'
import { makeTable } from 'test-app/grid/fixtures'

const RUNS = 5
const JUMPS = 50
const median = (values: number[]) =>
  [...values].sort((a, b) => a - b)[Math.floor(values.length / 2)]!

module('Grid | performance', function (hooks) {
  setupRenderingTest(hooks)

  test('1M rows x 200 columns, 20 component columns: 50 viewport jumps', async function (assert) {
    const lattice: Record<number, LatticeColumnMeta> = {}
    for (let col = 1; col <= 20; col++) lattice[col] = { cell: BadgeCell }
    const table = makeTable({ rowCount: 1_000_000, colCount: 200, lattice })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} />
      </template>,
    )
    const scroller = find('.lt-scroller') as HTMLElement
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
    console.log(`Grid perf ${JSON.stringify(result)}`)
    assert.true(find('.lt-body .lt-row') !== null, 'rows render')
    assert.true(result.medianMs > 0, `median ${result.medianMs} ms for ${JUMPS} jumps`)
    await a11yAudit()
  })
})
