// LatticeGrid: pinned rows from the engine row pinning (ADR 0018). Top rows stay under the header
// and bottom rows stay at the end of the view while the other rows scroll.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, focus, render, scrollTo, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeSalesTable, manySales } from 'test-app/grid/row-fixtures'

const row = (ariaRow: number) => `.lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`

module('Grid | pinned rows', function (hooks) {
  setupRenderingTest(hooks)

  test('top and bottom rows stay in view, outside the scroll range', async function (assert) {
    const table = makeSalesTable({
      data: manySales(1, 50),
      initialState: { rowPinning: { top: ['s0-3'], bottom: ['s0-7'] } },
    })
    await render(
      <template><LatticeGrid @table={{table}} @label="Sales" @rowHeight={{32}} /></template>,
    )
    assert.dom('.lt-grid').hasAria('rowcount', '51')
    assert.dom(row(2)).hasAttribute('data-row-pinned', 'top')
    assert.dom(cell(2, 2)).hasText('City 3', 'the top row comes first')
    assert.dom(cell(3, 2)).hasText('City 0')
    assert.dom(row(51)).hasAttribute('data-row-pinned', 'bottom')
    assert.dom(cell(51, 2)).hasText('City 7', 'the bottom row comes last')

    const scroller = find('.lt-scroller') as HTMLElement
    const scale = scroller.getBoundingClientRect().height / scroller.offsetHeight
    const box = (aria: number) => {
      const rect = find(row(aria))!.getBoundingClientRect()
      const origin = scroller.getBoundingClientRect().top
      return { top: (rect.top - origin) / scale, bottom: (rect.bottom - origin) / scale }
    }
    const viewEnd = scroller.clientHeight
    assert.true(
      Math.abs(box(51).bottom - viewEnd) < 1,
      `the bottom row ends the view (${box(51).bottom})`,
    )

    await scrollTo(scroller, 0, 20 * 32)
    assert.true(Math.abs(box(2).top - 32) < 1, `the top row is under the header (${box(2).top})`)
    assert.true(Math.abs(box(51).bottom - viewEnd) < 1, 'the bottom row ends the view')
    assert.strictEqual(findAll(row(2)).length, 1)

    // The keys move through the pinned rows in their order.
    await focus(cell(2, 1))
    await triggerKeyEvent(cell(2, 1), 'keydown', 'ArrowDown')
    assert.dom(cell(3, 1)).isFocused()
    await a11yAuditChecked()
  })
})
