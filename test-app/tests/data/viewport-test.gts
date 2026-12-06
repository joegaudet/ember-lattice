// The viewport row model on LatticeGrid: the grid reports the rows in view, the source sends
// those rows and pushes their changes (plan 5.2). The perf part measures the live update gate.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, scrollTo, waitUntil } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { arrayDataSource, ViewportRowModel } from '@ember-lattice/data'
import PersonColumns from 'test-app/data/person-columns'
import {
  ControlledSource,
  KeptModel,
  people,
  peopleAllowList,
  serverFeatures,
} from 'test-app/data/fixtures'
import type { Person } from 'test-app/data/fixtures'

const ROW_H = 32
const SCROLLER = '.lt-scroller'
const row = (ariaRow: number) => find(`.lt-body .lt-row[aria-rowindex="${ariaRow}"]`)
const nameIn = (ariaRow: number) =>
  row(ariaRow)?.querySelector('[data-column-id="name"]')?.textContent?.trim()

function setup(count: number) {
  const inner = arrayDataSource(people(count), peopleAllowList)
  const source = new ControlledSource<Person>(inner)
  source.auto = true
  const kept = new KeptModel(ViewportRowModel.forGrid({ source }))
  return { inner, source, kept }
}

module('Data | viewport row model', function (hooks) {
  setupRenderingTest(hooks)

  test('asks for the rows in view and applies the pushed changes in place', async function (assert) {
    const { inner, source, kept } = setup(1000)
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const model = kept.model
    await waitUntil(() => nameIn(2) === 'Person 0')
    assert.dom('.lt-grid').hasAria('rowcount', '1001')
    const first = source.requests[0]!.range
    assert.true('start' in first && first.start === 0 && first.end < 100, 'only the rows in view')

    const element = row(3)
    inner.push({ v: 1, update: [{ id: 1, name: 'Ada', team: 'red', salary: 1 }] })
    await waitUntil(() => nameIn(3) === 'Ada')
    assert.strictEqual(row(3), element, 'the same row element')

    await scrollTo(SCROLLER, 0, 500 * ROW_H)
    await waitUntil(() => nameIn(502) === 'Person 500')
    const last = source.requests.at(-1)!.range
    assert.true('start' in last && last.start > 400, 'a new range after the scroll')
    await a11yAuditChecked()
    model.disconnect()
  })

  test('perf: 1,000 row updates a second, and the dropped frames', async function (assert) {
    const { inner, kept } = setup(1000)
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const model = kept.model
    await waitUntil(() => nameIn(2) === 'Person 0')
    const frames: number[] = []
    let running = true
    const tick = (time: number) => {
      frames.push(time)
      if (running) requestAnimationFrame(tick)
    }
    requestAnimationFrame(tick)
    let n = 0
    // 10 updates every 10 ms: 1,000 updates a second, on the rows in view.
    const timer = setInterval(() => {
      const update = Array.from({ length: 10 }, (_, k) => {
        const id = (n + k) % 12
        return { id, name: `Live ${n + k}`, team: 'red', salary: n }
      })
      n += 10
      inner.push({ v: 1, update })
    }, 10)
    await new Promise(resolve => setTimeout(resolve, 2000))
    clearInterval(timer)
    running = false
    const gaps = frames.slice(1).map((t, i) => t - frames[i]!)
    const dropped = gaps.reduce(
      (sum, gap) => sum + Math.max(Math.round(gap / (1000 / 60)) - 1, 0),
      0,
    )
    const longest = Math.max(...gaps)
    console.log(
      `viewport live updates: ${n} updates, ${frames.length} frames, ${dropped} dropped, longest ${longest.toFixed(1)} ms`,
    )
    assert.true(n >= 1500, `${n} updates sent`)
    assert.ok(true, `dropped frames: ${dropped} (not a gate)`)
    await waitUntil(() => /^Live/.test(nameIn(2) ?? ''))
    await a11yAuditChecked()
    model.disconnect()
  })
})
