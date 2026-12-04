// Spike S4 (docs/prd/2026-12-01-lattice-plan/index.html section 11): pinned columns, column virtualization, RTL, sticky group row.
// Evidence for docs/adr/0004-pinned-columns-rtl/index.html. Spike code: throwaway.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render, scrollTo } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import PinnedGrid, { COL_COUNT, ROW_COUNT } from 'test-app/spikes/s4/pinned-grid'

const SCROLLER = '.s4-scroller'
const rectOf = (el: Element) => el.getBoundingClientRect()
const near = (assert: Assert, actual: number, expected: number, message: string) =>
  assert.true(Math.abs(actual - expected) < 1, `${message} (${actual} vs ${expected})`)
// The test container is scaled, so the checks compare rects with rects only.
const cellIn = (row: Element, col: number) => row.querySelector(`[aria-colindex="${col}"]`)!

module('Spike | S4 pinned columns', function (hooks) {
  setupRenderingTest(hooks)

  for (const dir of ['ltr', 'rtl'] as const) {
    const sign = dir === 'ltr' ? 1 : -1

    test(`[${dir}] pinned cells stay at the inline-start and inline-end edges after a horizontal scroll`, async function (assert) {
      await render(<template><PinnedGrid @dir={{dir}} /></template>)
      await scrollTo(SCROLLER, sign * 1500, 0)
      const scroller = find(SCROLLER)!
      assert.strictEqual(scroller.scrollLeft, sign * 1500, 'the grid scrolled')
      const box = rectOf(scroller)

      for (const row of [find('[aria-rowindex="1"]')!, find('[aria-rowindex="5"]')!]) {
        const first = rectOf(cellIn(row, 1))
        const second = rectOf(cellIn(row, 2))
        const last = rectOf(cellIn(row, COL_COUNT))
        if (dir === 'ltr') {
          near(assert, first.left, box.left, 'pinned column 1 is at the inline-start edge')
          near(assert, second.left, first.right, 'pinned column 2 is next to column 1')
          near(assert, last.right, box.right, 'the end-pinned column is at the inline-end edge')
        } else {
          near(assert, first.right, box.right, 'pinned column 1 is at the inline-start edge')
          near(assert, second.right, first.left, 'pinned column 2 is next to column 1')
          near(assert, last.left, box.left, 'the end-pinned column is at the inline-end edge')
        }
      }
      await a11yAudit()
    })

    test(`[${dir}] middle columns outside the range are not in the DOM`, async function (assert) {
      await render(<template><PinnedGrid @dir={{dir}} /></template>)
      const row = '[aria-rowindex="5"]'
      assert.dom(`${row} [aria-colindex="3"]`).exists('the first middle column is in range')
      assert.dom(`${row} [aria-colindex="40"]`).doesNotExist('a far middle column is not')

      await scrollTo(SCROLLER, sign * 1500, 0)
      assert.dom(`${row} [aria-colindex="3"]`).doesNotExist('a column scrolled past is removed')
      assert.dom(`${row} [aria-colindex="18"]`).exists('a column in view is rendered')
      assert.dom(`${row} [aria-colindex="40"]`).doesNotExist('a far middle column is not')
      assert.true(findAll(`${row} [role="gridcell"]`).length < 15, 'only the range is rendered')
      await a11yAudit()
    })

    test(`[${dir}] the sticky group row stays at the top during vertical scroll`, async function (assert) {
      await render(<template><PinnedGrid @dir={{dir}} /></template>)
      await scrollTo(SCROLLER, sign * 800, 1500)
      const box = rectOf(find(SCROLLER)!)
      const header = rectOf(find('[aria-rowindex="1"]')!)
      const group = rectOf(find('[aria-rowindex="2"]')!)
      near(assert, header.top, box.top, 'the header row is at the top')
      near(assert, group.top, header.bottom, 'the group row is under the header row')
      const label = rectOf(find('.s4-group-label')!)
      if (dir === 'ltr') near(assert, label.left, box.left, 'the group label is at inline start')
      else near(assert, label.right, box.right, 'the group label is at inline start')
      await a11yAudit()
    })

    test(`[${dir}] ARIA: role, counts and indexes on the rendered rows and cells`, async function (assert) {
      await render(<template><PinnedGrid @dir={{dir}} /></template>)
      await scrollTo(SCROLLER, sign * 1500, 0)
      assert
        .dom('[role="grid"]')
        .hasAttribute('aria-rowcount', String(ROW_COUNT + 2))
        .hasAttribute('aria-colcount', String(COL_COUNT))

      const rows = findAll('[role="row"]')
      assert.deepEqual(
        rows.map(r => Number(r.getAttribute('aria-rowindex'))),
        Array.from({ length: ROW_COUNT + 2 }, (_, i) => i + 1),
        'every row has its aria-rowindex, in DOM order',
      )
      const cols = findAll('[aria-rowindex="5"] [role="gridcell"]').map(c =>
        Number(c.getAttribute('aria-colindex')),
      )
      assert.deepEqual(cols.slice(0, 2), [1, 2], 'the start-pinned columns come first')
      assert.strictEqual(cols.at(-1), COL_COUNT, 'the end-pinned column comes last')
      const middle = cols.slice(2, -1)
      assert.deepEqual(
        middle,
        Array.from({ length: middle.length }, (_, i) => middle[0]! + i),
        'the middle columns are one contiguous range',
      )
      assert.dom('[aria-rowindex="1"] [role="columnheader"]').exists({ count: cols.length })
      await a11yAudit()
    })
  }
})
