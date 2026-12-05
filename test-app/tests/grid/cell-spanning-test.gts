// LatticeGrid: merged cells from the engine cell spanning (ADR 0018). A cell spans rows with
// `aria-rowspan` and columns with `aria-colspan`. A covered cell is not in the grid.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { SALES, rowFeatures, saleId } from 'test-app/grid/row-fixtures'

const row = (ariaRow: number) => `.lt-body .lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`
const size = (selector: string) => {
  const element = find(selector) as HTMLElement
  return { width: element.offsetWidth, height: element.offsetHeight }
}

module('Grid | cell spanning', function (hooks) {
  setupRenderingTest(hooks)

  test('cells merge across rows and columns', async function (assert) {
    // The span options have no <g.Column> arg, so they go in @columnDef.
    const spanRows = { spanRows: true }
    const spanCity = { spanColumns: ({ row: r }: { row: GridRow }) => (r.id === 's3' ? 2 : 1) }
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <g.Column @id="region" @label="Region" @size={{120}} @columnDef={{spanRows}} />
          <g.Column @id="city" @label="City" @size={{120}} @columnDef={{spanCity}} />
          <g.Column @id="amount" @label="Amount" @size={{100}} />
        </LatticeGrid>
      </template>,
    )
    // East is rows s1 to s3 (aria rows 2 to 4).
    assert.dom(cell(2, 1)).hasAria('rowspan', '3').hasText('East')
    assert.strictEqual(size(cell(2, 1)).height, 96, 'the merged cell is three rows high')
    assert.dom(cell(3, 1)).doesNotExist('a covered cell is not in the grid')
    assert.dom(cell(4, 1)).doesNotExist()
    assert.dom(cell(3, 2)).hasText('Boston', 'the next cell keeps its column')
    assert.strictEqual(
      find(cell(3, 2))!.getBoundingClientRect().left,
      find(cell(2, 2))!.getBoundingClientRect().left,
    )
    // s3 (aria row 4): City spans City and Amount.
    assert.dom(cell(4, 2)).hasAria('colspan', '2').hasText('Albany')
    assert.strictEqual(size(cell(4, 2)).width, 220)
    assert.dom(cell(4, 3)).doesNotExist()
    assert.strictEqual(findAll(`${row(5)} > [role="gridcell"]`).length, 3, 'West starts a new run')
    assert.dom(cell(5, 1)).hasAria('rowspan', '3')
    await a11yAuditChecked()
  })

  test('a merge of two rows and three columns keeps the next cell in its column', async function (assert) {
    const inMerge = (id: string) => id === 's1' || id === 's2'
    const merge = {
      spanRows: ({ row: r }: { row: GridRow }) => r.id === 's2',
      spanColumns: ({ row: r }: { row: GridRow }) => (inMerge(r.id) ? 3 : 1),
    }
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <g.Column @id="region" @label="Region" @size={{100}} @columnDef={{merge}} />
          <g.Column @id="city" @label="City" @size={{100}} />
          <g.Column @id="id" @label="ID" @size={{100}} />
          <g.Column @id="amount" @label="Amount" @size={{100}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(cell(2, 1)).hasAria('rowspan', '2').hasAria('colspan', '3')
    assert.dom(cell(3, 1)).doesNotExist('the second row of the merge is covered')
    const after = find(cell(3, 4))!.getBoundingClientRect().left
    const above = find(cell(2, 4))!.getBoundingClientRect().left
    assert.strictEqual(after, above, 'the cell after the merge is under the cell above it')
    await a11yAuditChecked()
  })
})
