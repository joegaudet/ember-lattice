// Spike S2 (docs/prd/2026-12-01-lattice-plan/index.html section 11): row recycling, correctness and cost.
// Evidence for docs/adr/0002-row-recycling/index.html. Spike code: throwaway.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  fillIn,
  find,
  focus,
  render,
  rerender,
  scrollTo,
  triggerKeyEvent,
} from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import SpikeGrid, {
  EditStore,
  FULL_COL,
  ROW_H,
  STORE_COL,
  VIEW_H,
  type Mode,
} from 'test-app/spikes/s2/grid'

const SCROLLER = '.s2-scroller'
const cellSel = (row: number, col: number) =>
  `[role="row"][data-row-id="r${row}"] [role="gridcell"][aria-colindex="${col + 1}"]`
const rowIdOf = (el: Element) => el.closest<HTMLElement>('[role="row"]')?.dataset['rowId']

// Each contract test runs against all three renderers. A renderer that fails a contract test
// is the losing alternative for that test: it is skipped with the reason, never deleted.
const losers: Record<string, Partial<Record<Mode, string>>> = {
  'a stateful cell does not carry its state to another row': {
    slots:
      'losing alternative: a slot keeps its component instance, so @tracked state leaks to the next row',
  },
  'the focused cell survives a far scroll and back, with DOM focus kept': {
    slots: 'losing alternative: the focused element is reused for another row',
    keyed: 'losing alternative: the focused row leaves the range and its element is destroyed',
  },
  'a cell in edit mode keeps its editor, its focus and its draft through a far scroll': {
    slots: 'losing alternative: the editor slot is reused for another row and the editor goes away',
    keyed: 'losing alternative: the row with the editor leaves the range and the editor goes away',
  },
}

function contract(name: string, body: (assert: Assert, mode: Mode) => Promise<void>) {
  for (const mode of ['slots', 'keyed', 'hybrid'] as const) {
    const reason = losers[name]?.[mode]
    if (reason) {
      test.skip(`[${mode}] ${name} (${reason})`, async function (assert) {
        await body(assert, mode)
      })
    } else {
      test(`[${mode}] ${name}`, async function (assert) {
        await body(assert, mode)
      })
    }
  }
}

module('Spike | S2 row recycling', function (hooks) {
  setupRenderingTest(hooks)

  contract(
    'a stateful cell does not carry its state to another row',
    async function (assert, mode) {
      await render(<template><SpikeGrid @mode={{mode}} /></template>)
      await click(`${cellSel(0, FULL_COL)} button`)
      assert.dom(`${cellSel(0, FULL_COL)} button`).hasAttribute('aria-expanded', 'true')

      await scrollTo(SCROLLER, 0, 200 * ROW_H)
      assert.dom(`[data-col="${FULL_COL}"] button[aria-expanded="true"]`).doesNotExist()
      await a11yAudit()
    },
  )

  contract(
    'cell.state keeps state by row ID and column ID under recycling',
    async function (assert, mode) {
      await render(<template><SpikeGrid @mode={{mode}} /></template>)
      await click(`${cellSel(0, STORE_COL)} button`)

      await scrollTo(SCROLLER, 0, 200 * ROW_H)
      assert.dom(`[data-col="${STORE_COL}"] button[aria-expanded="true"]`).doesNotExist()

      await scrollTo(SCROLLER, 0, 0)
      assert.dom(`${cellSel(0, STORE_COL)} button`).hasAttribute('aria-expanded', 'true')
      assert.dom(`${cellSel(1, STORE_COL)} button`).hasAttribute('aria-expanded', 'false')
      await a11yAudit()
    },
  )

  contract(
    'the focused cell survives a far scroll and back, with DOM focus kept',
    async function (assert, mode) {
      await render(<template><SpikeGrid @mode={{mode}} /></template>)
      await focus(cellSel(2, 3))
      const el = find(cellSel(2, 3))!
      assert.strictEqual(document.activeElement, el, 'the cell has focus')

      for (const top of [5000 * ROW_H, 0]) {
        await scrollTo(SCROLLER, 0, top)
        assert.true(el.isConnected, `the element is in the DOM at scrollTop ${top}`)
        assert.strictEqual(document.activeElement, el, `the element has focus at scrollTop ${top}`)
        assert.strictEqual(rowIdOf(el), 'r2', `the element shows row r2 at scrollTop ${top}`)
      }
      assert.strictEqual(
        document.querySelectorAll('[role="row"][aria-rowindex="3"]').length,
        1,
        'the held row renders once',
      )
      await a11yAudit()
    },
  )

  contract(
    'a cell in edit mode keeps its editor, its focus and its draft through a far scroll',
    async function (assert, mode) {
      const edits = new EditStore()
      await render(<template><SpikeGrid @mode={{mode}} @edits={{edits}} /></template>)
      await focus(cellSel(3, 4))
      await triggerKeyEvent(cellSel(3, 4), 'keydown', 'Enter')
      await fillIn('.s2-editor input', 'draft text')
      const input = find('.s2-editor input')!
      const cell = find(cellSel(3, 4))!

      for (const top of [5000 * ROW_H, 0]) {
        await scrollTo(SCROLLER, 0, top)
        assert.true(input.isConnected, `the editor is in the DOM at scrollTop ${top}`)
        assert.strictEqual(
          document.activeElement,
          input,
          `the editor has focus at scrollTop ${top}`,
        )
        assert.strictEqual((input as HTMLInputElement).value, 'draft text')
        assert.strictEqual(edits.draft.value, 'draft text', 'the Formwright draft is kept')
        assert.true(cell.isConnected, `the edited cell is held at scrollTop ${top}`)
        assert.strictEqual(rowIdOf(cell), 'r3')
      }
      if (mode === 'hybrid') {
        // The overlay is anchored to the cell (rects only: the test container is scaled).
        const overlay = find('.s2-overlay')!.getBoundingClientRect()
        const anchor = cell.getBoundingClientRect()
        assert.true(Math.abs(overlay.top - anchor.top) < 1, 'the overlay is at the cell top')
        assert.true(Math.abs(overlay.left - anchor.left) < 1, 'the overlay is at the cell start')
      }
      await a11yAudit()
    },
  )

  test('evidence: pure slot recycling leaks @tracked cell state to another row', async function (assert) {
    await render(<template><SpikeGrid @mode="slots" /></template>)
    await click(`${cellSel(0, FULL_COL)} button`)
    await scrollTo(SCROLLER, 0, 200 * ROW_H)
    assert
      .dom(`[data-col="${FULL_COL}"] button[aria-expanded="true"]`)
      .exists({ count: 1 }, 'another row now shows the expanded state of row r0')
    await a11yAudit()
  })

  module('cost', function () {
    const RUNS = 5
    const median = (xs: number[]) => [...xs].sort((a, b) => a - b)[Math.floor(xs.length / 2)]!

    // Moves scrollTop and renders, without the settled() poll, so the time is the render cost.
    async function step(scroller: HTMLElement, top: number) {
      scroller.scrollTop = top
      scroller.dispatchEvent(new Event('scroll'))
      await rerender()
      void document.body.offsetHeight
    }

    async function measure(scroller: HTMLElement, grid: Element, stepPx: number, steps: number) {
      const times: number[] = []
      let created = 0
      let textUpdates = 0
      for (let run = 0; run < RUNS; run++) {
        // rerender() settles in microtasks only. Without a timer task between runs, the test is
        // one long main-thread task, and testem's socket heartbeat (5 s) can fail (ADR 0002).
        await new Promise(done => setTimeout(done, 0))
        await step(scroller, 0)
        const records: MutationRecord[] = []
        const observer = new MutationObserver(rs => records.push(...rs))
        observer.observe(grid, { childList: true, subtree: true, characterData: true })
        const t0 = performance.now()
        for (let k = 1; k <= steps; k++) await step(scroller, k * stepPx)
        times.push(performance.now() - t0)
        records.push(...observer.takeRecords())
        observer.disconnect()
        if (run === 0) {
          for (const r of records) {
            if (r.type === 'characterData') textUpdates++
            for (const n of r.addedNodes) {
              if (n instanceof Element) created += 1 + n.getElementsByTagName('*').length
            }
          }
        }
      }
      return { medianMs: Number(median(times).toFixed(1)), created, textUpdates }
    }

    // One test for each renderer and scenario, so each test is short. The order of the
    // renderers stays A, B, hybrid. Idle is the baseline: no scroll change, only the
    // test-helper cost.
    const scenarios = {
      idle: { stepPx: 0, steps: 200, title: '200 steps with no scroll change' },
      jumps: { stepPx: VIEW_H, steps: 50, title: 'scroll through 50 viewports' },
      rows: { stepPx: ROW_H, steps: 200, title: 'scroll through 200 single rows' },
    } as const

    for (const mode of ['slots', 'keyed', 'hybrid'] as const) {
      for (const [scenario, { stepPx, steps, title }] of Object.entries(scenarios)) {
        test(`[${mode}] ${scenario}: ${title}`, async function (assert) {
          await render(<template><SpikeGrid @mode={{mode}} /></template>)
          const scroller = find(SCROLLER) as HTMLElement
          const grid = find('[role="grid"]')!
          const result = await measure(scroller, grid, stepPx, steps)
          console.log(`S2 cost ${JSON.stringify({ mode, scenario, ...result })}`)

          if (scenario === 'idle') {
            assert.strictEqual(result.created, 0, 'no scroll change creates no elements')
          } else if (mode === 'slots') {
            assert.strictEqual(result.created, 0, 'slot recycling creates no elements on scroll')
          } else if (scenario === 'jumps') {
            assert.true(result.created > 0, `${mode} creates elements on scroll`)
          }
          assert.true(Number.isFinite(result.medianMs))
          await a11yAudit()
        })
      }
    }
  })
})
