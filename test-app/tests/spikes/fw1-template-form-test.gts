// Spike FW-1 (docs/prd/2026-12-04-template-configuration/index.html): the registry and the cell
// block path, in one render. Evidence for docs/adr/0028-template-is-the-configuration/index.html.
// The checks of the first render and of an `{{#if}}` column are in
// tests/grid/template-form-test.gts. This file measures the cost: the template form against the
// engine form, with the same columns. The medians go to the browser log, as in the grid perf
// test. The development build is slower than a production build: read the ratios.
//
// Result (2026-12-05, development build, headless Chromium):
// - First render, 50k x 20: template 152 ms, engine 167 ms (ratio 0.9).
// - Scroll, 1M x 200, 20 block columns, 50 jumps: template 3.9 to 4.4 s, engine 3.5 to 3.9 s
//   (ratio 1.0 to 1.2 in 4 runs). One slow jump (0.7 to 2.7 s) shows in some runs of both forms.
// - The losing alternative, "cell mode": each block cell rendered the whole declarations block,
//   and only the declaration of its column rendered the block. With 132 block cells in view, 5
//   jumps took 7.9 s against 0.39 s (ratio 20), and one jump took 1.9 s. The kept path renders
//   the declarations one more time, after the grid, and each block column renders its block into
//   an anchor in each of its cells, with `in-element`.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, rerender, scrollTo } from '@ember/test-helpers'
import { LatticeGrid } from '@ember-lattice/ember'
import type { LatticeColumnMeta } from '@ember-lattice/ember'
import { BadgeCell } from 'test-app/grid/demo-grid'
import { makeTable, valueAt } from 'test-app/grid/fixtures'
import type { DemoRow } from 'test-app/grid/fixtures'

const RUNS = 5
const JUMPS = 50
const median = (values: number[]) =>
  [...values].sort((a, b) => a - b)[Math.floor(values.length / 2)]!
const round = (value: number) => Math.round(value * 10) / 10

interface SpikeColumn {
  id: string
  label: string
  value: (row: DemoRow) => string | number
}

const spikeColumns = (from: number, to: number): SpikeColumn[] =>
  Array.from({ length: to - from }, (_, i) => {
    const col = from + i
    return { id: `c${col}`, label: `Column ${col}`, value: (row: DemoRow) => valueAt(row.index, col) }
  })

const rowsOf = (count: number): DemoRow[] => Array.from({ length: count }, (_, index) => ({ index }))

/** The time of one render, to the layout. */
async function timeRender(body: () => Promise<void>) {
  const start = performance.now()
  await body()
  void document.body.offsetHeight
  return performance.now() - start
}

/** 50 viewport jumps: the time of all, and of the slowest one. */
async function timeJumps(runs = RUNS, jumps = JUMPS) {
  const scroller = find('.lt-scroller') as HTMLElement
  const step = scroller.clientHeight
  const totals: number[] = []
  let slowest = 0
  for (let run = 0; run < runs; run++) {
    await scrollTo(scroller, 0, 0)
    const start = performance.now()
    for (let jump = 1; jump <= jumps; jump++) {
      const at = performance.now()
      scroller.scrollTop = jump * step
      scroller.dispatchEvent(new Event('scroll'))
      await rerender()
      void document.body.offsetHeight
      slowest = Math.max(slowest, performance.now() - at)
    }
    totals.push(performance.now() - start)
  }
  return { medianMs: round(median(totals)), slowestJumpMs: round(slowest) }
}

module('Spike FW-1 | template form cost', function (hooks) {
  setupRenderingTest(hooks)

  test('first render, 50k rows x 20 columns: the template form against the engine form', async function (assert) {
    const engine: number[] = []
    const template: number[] = []
    const columns = spikeColumns(0, 20)
    for (let run = 0; run < RUNS; run++) {
      const table = makeTable({ rowCount: 50_000, colCount: 20 })
      engine.push(
        await timeRender(() =>
          render(<template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>),
        ),
      )
      const data = rowsOf(50_000)
      template.push(
        await timeRender(() =>
          render(
            <template>
              <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
                {{#each columns as |col|}}
                  <g.Column @id={{col.id}} @label={{col.label}} @value={{col.value}} @size={{100}} />
                {{/each}}
              </LatticeGrid>
            </template>,
          ),
        ),
      )
    }
    const result = {
      engineMs: round(median(engine)),
      templateMs: round(median(template)),
      ratio: round(median(template) / median(engine)),
    }
    console.log(`FW-1 first render ${JSON.stringify(result)}`)
    assert.dom('.lt-grid').hasAria('colcount', '20')
    assert.true(result.templateMs > 0, `template ${result.templateMs} ms, engine ${result.engineMs} ms`)
  })

  test('1M rows x 200 columns, 20 block columns: 50 viewport jumps, both forms', async function (assert) {
    const lattice: Record<number, LatticeColumnMeta> = {}
    for (let col = 1; col <= 20; col++) lattice[col] = { cell: BadgeCell }
    const table = makeTable({ rowCount: 1_000_000, colCount: 200, lattice })
    await render(<template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>)
    const engine = await timeJumps()

    const data = rowsOf(1_000_000)
    const first = spikeColumns(0, 1)
    const blocks = spikeColumns(1, 21)
    const plain = spikeColumns(21, 200)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          {{#each first as |col|}}
            <g.Column @id={{col.id}} @label={{col.label}} @value={{col.value}} @size={{100}} />
          {{/each}}
          {{#each blocks as |col|}}
            <g.Column @id={{col.id}} @label={{col.label}} @value={{col.value}} @size={{100}}>
              <:cell as |c|><span class="demo-badge" data-slot="badge">{{c.text}}</span></:cell>
            </g.Column>
          {{/each}}
          {{#each plain as |col|}}
            <g.Column @id={{col.id}} @label={{col.label}} @value={{col.value}} @size={{100}} />
          {{/each}}
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAria('colcount', '200')
    assert.dom('.lt-body [data-column-id="c1"] [data-slot="badge"]').exists()
    const template = await timeJumps()
    const result = { engine, template, ratio: round(template.medianMs / engine.medianMs) }
    const columns = find('.lt-grid')?.getAttribute('aria-colcount')
    const cells = document.querySelectorAll('.lt-body [data-slot="badge"]').length
    console.log(`FW-1 scroll: ${cells} block cells in view, ${columns} columns`)
    console.log(`FW-1 scroll ${JSON.stringify(result)}`)
    assert.true(template.medianMs > 0, `template ${template.medianMs} ms, engine ${engine.medianMs} ms`)
  })
})
