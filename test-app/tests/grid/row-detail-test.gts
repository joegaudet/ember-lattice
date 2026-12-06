// LatticeGrid: full-width rows, master/detail rows and measured row heights (ADR 0018).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import Component from '@glimmer/component'
import type { TOC } from '@ember/component/template-only'
import { htmlSafe } from '@ember/template'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow, LatticeCellSignature } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'

const row = (ariaRow: number) => `.lt-grid[aria-label="Orders"] .lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`
const topOf = (selector: string) => {
  const element = find(selector) as HTMLElement
  const scale = element.getBoundingClientRect().height / element.offsetHeight
  return element.getBoundingClientRect().top / scale
}

const Banner: TOC<{ Args: { row: GridRow } }> = <template>
  <strong class="banner">Banner {{@row.id}}</strong>
</template>

const Detail: TOC<{ Args: { row: GridRow } }> = <template>
  <div class="detail" style="block-size: 120px">Detail of {{@row.id}}</div>
</template>

class NestedDetail extends Component<{ Args: { row: GridRow } }> {
  lines = demoRows(3)
  <template>
    <div style="block-size: 160px">
      <LatticeGrid
        @data={{this.lines}}
        @getRowId={{demoRowId}}
        @label="Lines of {{@row.id}}"
        @rowHeight={{32}}
        as |g|
      >
        <DemoColumns @g={{g}} @count={{2}} />
      </LatticeGrid>
    </div>
  </template>
}

/** A cell that is 20px high on even rows and 64px high on odd rows. */
class TallCell extends Component<LatticeCellSignature> {
  get style() {
    return htmlSafe(`display: block; block-size: ${this.args.row.index % 2 ? 64 : 20}px`)
  }
  <template>
    <span class="tall" style={{this.style}}>{{@row.index}}</span>
  </template>
}

const isBanner = (r: GridRow) => r.id === 'r2'

module('Grid | full-width and detail rows', function (hooks) {
  setupRenderingTest(hooks)

  test('a full-width row has one cell across all columns', async function (assert) {
    const data = demoRows(10)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          @isFullWidthRow={{isBanner}}
          @fullWidthRow={{Banner}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(findAll(`${row(4)} > [role="gridcell"]`).length, 1, 'one cell')
    assert
      .dom(`${row(4)} > [role="gridcell"]`)
      .hasAria('colspan', '3')
      .hasAria('colindex', '1')
    assert.dom(`${row(4)} .banner`).hasText('Banner r2')
    await focus(cell(3, 2))
    await triggerKeyEvent(cell(3, 2), 'keydown', 'ArrowDown')
    assert.dom(`${row(4)} > [role="gridcell"]`).isFocused('the arrow keys reach the row')
    await triggerKeyEvent(`${row(4)} > [role="gridcell"]`, 'keydown', 'ArrowDown')
    assert.dom(cell(5, 1)).isFocused('and leave it')
    await a11yAuditChecked()
  })

  test('master/detail: the toggle shows a detail row of measured height under the row', async function (assert) {
    const data = demoRows(10)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          @detailRow={{Detail}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    const toggle = `${cell(3, 1)} .lt-detail-toggle`
    assert.dom(toggle).hasAria('expanded', 'false').hasAria('label', 'Details')
    assert.dom('.lt-grid').hasAria('rowcount', '11')
    await click(toggle)
    assert.dom(toggle).hasAria('expanded', 'true')
    assert.dom('.lt-grid').hasAria('rowcount', '12')
    assert.dom(row(4)).hasClass('lt-detail-row')
    assert.dom(`${row(4)} > [role="gridcell"]`).hasAria('colspan', '2')
    assert.dom(`${row(4)} .detail`).hasText('Detail of r1')
    assert.dom(cell(5, 1)).hasText('2', 'the next row follows the detail row')
    const gap = topOf(row(5)) - topOf(row(4))
    assert.true(gap >= 120, `the detail row has its measured height (${gap})`)
    await click(toggle)
    assert.dom('.lt-grid').hasAria('rowcount', '11')
    assert.dom(cell(4, 1)).hasText('2')
    await a11yAuditChecked()
  })

  test('a nested grid in a detail row keeps its own keys and focus', async function (assert) {
    const data = demoRows(5)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          @detailRow={{NestedDetail}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    await click(`${cell(2, 1)} .lt-detail-toggle`)
    assert.strictEqual(findAll('[role="grid"]').length, 2)
    const innerCell = (r: number, c: number) =>
      `[aria-label="Lines of r0"] .lt-row[aria-rowindex="${r}"] > [aria-colindex="${c}"]`
    await focus(innerCell(2, 1))
    await triggerKeyEvent(innerCell(2, 1), 'keydown', 'ArrowDown')
    assert.dom(innerCell(3, 1)).isFocused('the inner grid moves its own active cell')
    assert.dom(cell(2, 1)).hasAttribute('tabindex', '0', 'the outer active cell stays')
    await a11yAuditChecked()
  })

  test('auto row height: each row has the height of its content', async function (assert) {
    const data = demoRows(20)
    const columnArgs = { 1: { cell: TallCell } }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight="auto"
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    const height = (aria: number) => (find(row(aria)) as HTMLElement).offsetHeight
    assert.true(height(3) >= 64, `an odd row is tall (${height(3)})`)
    assert.true(height(2) < 64, `an even row is short (${height(2)})`)
    const step = topOf(row(4)) - topOf(row(3))
    assert.true(Math.abs(step - height(3)) < 1, `the next row starts after it (${step})`)
    // The theme wraps the text of a measured row by this attribute, not by the style attribute,
    // which the grid writes on each scroll.
    assert.dom(row(2)).hasAttribute('data-measured')
    assert.dom(`${row(2)} > .lt-cell`).hasStyle({ textWrapMode: 'wrap' })
    await a11yAuditChecked()
  })

  test('a row of a fixed height has no data-measured, and its text does not wrap', async function (assert) {
    const data = demoRows(5)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(row(2)).doesNotHaveAttribute('data-measured')
    assert.dom(`${row(2)} > .lt-cell`).hasStyle({ textWrapMode: 'nowrap' })
    await a11yAuditChecked()
  })
})
