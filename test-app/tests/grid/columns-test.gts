// LatticeGrid: column virtualization, pinned columns and RTL (ADR 0004).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  find,
  findAll,
  focus,
  render,
  scrollTo,
  settled,
  triggerKeyEvent,
} from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'

const SCROLLER = '.lt-scroller'
const rectOf = (el: Element) => el.getBoundingClientRect()
const near = (assert: Assert, actual: number, expected: number, message: string) =>
  assert.true(Math.abs(actual - expected) < 1, `${message} (${actual} vs ${expected})`)
const colIndexes = (row: Element) =>
  [...row.querySelectorAll('[aria-colindex]')].map(c => Number(c.getAttribute('aria-colindex')))

module('Grid | columns', function (hooks) {
  setupRenderingTest(hooks)

  test('renders only the center columns in view, with spacers that keep the row width', async function (assert) {
    const data = demoRows(20)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{50}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAria('colcount', '50')
    const row = find('.lt-body .lt-row[aria-rowindex="3"]')!
    const before = colIndexes(row)
    assert.true(before.length < 12, `a range of columns is rendered (${before.join(', ')})`)
    assert.strictEqual(before[0], 1)
    assert.dom(row).hasStyle({ width: '5000px' }, 'the row is as wide as all columns')

    await scrollTo(SCROLLER, 2000, 0)
    const after = colIndexes(find('.lt-body .lt-row[aria-rowindex="3"]')!)
    assert.true(after.includes(21) && !after.includes(5), `the range moved (${after.join(', ')})`)
    const header = find('.lt-header-row')!
    assert.true(colIndexes(header).includes(21), 'the header row has the same range')
    const spacers = findAll('.lt-body .lt-row[aria-rowindex="3"] > .lt-spacer')
    assert.true(spacers.length >= 1, 'a spacer stands for the columns that are not rendered')
    assert.dom(spacers[0]).hasAria('hidden', 'true')
    await a11yAuditChecked()
  })

  test('the active cell stays in the DOM after a far scroll on both axes: one tab stop', async function (assert) {
    const data = demoRows(10_000)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{50}} />
        </LatticeGrid>
      </template>,
    )
    const cell = find('.lt-row[aria-rowindex="3"] > [aria-colindex="2"]')!
    await focus(cell)
    await scrollTo(SCROLLER, 3000, 5000 * 32)
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    assert.strictEqual(document.activeElement, cell, 'the active cell keeps DOM focus')
    await triggerKeyEvent(cell, 'keydown', 'ArrowRight')
    assert.dom(document.activeElement).hasAria('colindex', '3')
    await a11yAuditChecked()
  })

  test('a column range change does not move the focused cell: no blur, same element', async function (assert) {
    const data = demoRows(20)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{50}} />
        </LatticeGrid>
      </template>,
    )
    // Columns are 100 px. At scrollLeft 350 the range starts at column index 2 (overscan 1),
    // so columns 0 and 1 leave before it: a keyed list then moves the cell of column 2.
    const cell = find('.lt-row[aria-rowindex="3"] > [aria-colindex="3"]')!
    await focus(cell)
    let blurs = 0
    cell.addEventListener('focusout', () => blurs++)
    await scrollTo(SCROLLER, 350, 0)
    const now = colIndexes(find('.lt-body .lt-row[aria-rowindex="3"]')!)
    assert.true(!now.includes(1) && !now.includes(2), `the range moved (${now.join(', ')})`)
    assert.strictEqual(blurs, 0, 'the cell did not lose the focus')
    assert.strictEqual(document.activeElement, cell, 'the cell keeps DOM focus')
    await scrollTo(SCROLLER, 2500, 0)
    assert.strictEqual(blurs, 0, 'a far scroll does not move it either')
    assert.strictEqual(document.activeElement, cell)
    await a11yAuditChecked()
  })

  test('a script blur() on the active cell is a real blur: the grid does not take the focus back', async function (assert) {
    const data = demoRows(20)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{5}} />
        </LatticeGrid>
      </template>,
    )
    const cell = find('.lt-row[aria-rowindex="3"] > [aria-colindex="2"]') as HTMLElement
    await focus(cell)
    cell.blur()
    await settled()
    await new Promise(resolve => setTimeout(resolve, 0))
    assert.notStrictEqual(document.activeElement, cell, 'the focus stays out')
    assert.dom(cell).hasAttribute('tabindex', '0', 'the cell is still the tab stop')
    await a11yAuditChecked()
  })

  test('ArrowRight to a column outside the range scrolls it into view', async function (assert) {
    const data = demoRows(10)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{50}} />
        </LatticeGrid>
      </template>,
    )
    await focus('.lt-row[aria-rowindex="2"] > [aria-colindex="1"]')
    await triggerKeyEvent(document.activeElement!, 'keydown', 'End')
    assert.dom(document.activeElement).hasAria('colindex', '50')
    assert.true(find(SCROLLER)!.scrollLeft > 4000, 'the grid scrolled to the last column')
    await a11yAuditChecked()
  })

  for (const dir of ['ltr', 'rtl'] as const) {
    const sign = dir === 'ltr' ? 1 : -1

    test(`[${dir}] pinned cells stay at the inline-start and inline-end edges after a horizontal scroll`, async function (assert) {
      const data = demoRows(20)
      const initialState = { columnPinning: { start: ['c0', 'c1'], end: ['c42'] } }
      await render(
        <template>
          <LatticeGrid
            @data={{data}}
            @getRowId={{demoRowId}}
            @initialState={{initialState}}
            @label="Orders"
            @rowHeight={{32}}
            dir={{dir}}
            as |g|
          >
            <DemoColumns @g={{g}} @count={{43}} />
          </LatticeGrid>
        </template>,
      )
      assert.dom('.lt-header-cell[data-column-id="c0"]').hasAttribute('data-pinned', 'start')
      assert.dom('.lt-header-cell[data-column-id="c42"]').hasAttribute('data-pinned', 'end')
      assert
        .dom('.lt-row[aria-rowindex="3"] [data-column-id="c1"]')
        .hasAttribute('data-pinned', 'start')
        .hasAria('colindex', '2')
      await scrollTo(SCROLLER, sign * 1500, 0)
      const scroller = find(SCROLLER) as HTMLElement
      const box = rectOf(scroller)
      // Sticky cells hold to the scrollport. A classic vertical scrollbar is on the inline end
      // in LTR and on the left in RTL, so the scrollport ends that far inside the border box.
      const bar = ((scroller.offsetWidth - scroller.clientWidth) * box.width) / scroller.offsetWidth
      for (const row of [find('.lt-header-row')!, find('.lt-row[aria-rowindex="5"]')!]) {
        const first = rectOf(row.querySelector('[aria-colindex="1"]')!)
        const second = rectOf(row.querySelector('[aria-colindex="2"]')!)
        const last = rectOf(row.querySelector('[aria-colindex="43"]')!)
        if (dir === 'ltr') {
          near(assert, first.left, box.left, 'pinned column 1 is at the inline-start edge')
          near(assert, second.left, first.right, 'pinned column 2 is next to column 1')
          near(
            assert,
            last.right,
            box.right - bar,
            'the end-pinned column is at the inline-end edge',
          )
        } else {
          near(assert, first.right, box.right, 'pinned column 1 is at the inline-start edge')
          near(assert, second.right, first.left, 'pinned column 2 is next to column 1')
          near(assert, last.left, box.left + bar, 'the end-pinned column is at the inline-end edge')
        }
      }
      const middle = colIndexes(find('.lt-row[aria-rowindex="5"]')!)
      assert.false(middle.includes(3), 'the first middle column left the range')
      assert.true(middle.includes(18), `the range follows the scroll (${middle.join(', ')})`)
      await a11yAuditChecked()
    })
  }
})
