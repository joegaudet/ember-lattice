// LatticeGrid: the row number column (ADR 0018). It shows the display position of each row and
// is pinned at the inline start.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, render, scrollTo } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'

const row = (ariaRow: number) => `.lt-body .lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`

module('Grid | row numbers', function (hooks) {
  setupRenderingTest(hooks)

  test('the row number column shows the display position and is pinned at the start', async function (assert) {
    const data = demoRows(100)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} @rowNumbers={{true}} />
        </LatticeGrid>
      </template>,
    )
    assert
      .dom('.lt-header-cell[aria-colindex="1"]')
      .hasText('Row')
      .hasAttribute('data-pinned', 'start')
    assert.dom(cell(2, 1)).hasText('1').hasAttribute('data-pinned', 'start')
    assert.dom(cell(3, 1)).hasText('2')

    // A sort changes the rows, not the numbers.
    const header = '.lt-header-cell[data-column-id="c0"]'
    await click(header)
    // A number column can sort descending first.
    if (find(header)?.getAttribute('aria-sort') !== 'descending') await click(header)
    assert.dom(cell(2, 2)).hasText('99', 'sorted descending')
    assert.dom(cell(2, 1)).hasText('1')

    await scrollTo(find('.lt-scroller') as HTMLElement, 0, 50 * 32)
    assert.dom(cell(52, 1)).hasText('51')
    await a11yAuditChecked()
  })
})
