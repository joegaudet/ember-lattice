// LatticeGrid: client row groups and tree data from the engine (ADR 0018). The grid is a treegrid
// with the same group DOM as server groups (contract section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, focus, render, scrollTo, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import SaleColumns from 'test-app/grid/sale-columns'
import {
  SALES,
  TREE,
  manySales,
  rowFeatures,
  saleId,
  treeOptions,
} from 'test-app/grid/row-fixtures'

const row = (ariaRow: number) => `.lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`

module('Grid | client row groups', function (hooks) {
  setupRenderingTest(hooks)

  test('group rows have a level, a toggle, a label and the aggregates', async function (assert) {
    const byRegion = { grouping: ['region'] }
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @initialState={{byRegion}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SaleColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAttribute('role', 'treegrid').hasAria('rowcount', '3')
    assert.dom(row(2)).hasAria('level', '1').hasAria('expanded', 'false')
    assert.dom(`${cell(2, 1)} .lt-group-toggle`).hasAria('label', 'Expand')
    assert.dom(`${cell(2, 1)} .lt-group-label`).hasText('East (3)')
    assert.dom(cell(2, 3)).hasText('60', 'the group row shows the sum')
    assert.dom(`${cell(3, 1)} .lt-group-label`).hasText('West (3)')
    assert.dom(cell(3, 3)).hasText('150')

    await click(`${cell(2, 1)} .lt-group-toggle`)
    assert.dom('.lt-grid').hasAria('rowcount', '6')
    assert.dom(row(2)).hasAria('expanded', 'true')
    assert.dom(row(3)).hasAria('level', '2').doesNotHaveAria('expanded')
    assert.dom(cell(3, 2)).hasText('Boston')
    assert.dom(`${cell(6, 1)} .lt-group-label`).hasText('West (3)')
    await a11yAuditChecked()
  })

  test('Enter on a group row toggles it', async function (assert) {
    const byRegion = { grouping: ['region'] }
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @initialState={{byRegion}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SaleColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await focus(cell(3, 2))
    await triggerKeyEvent(cell(3, 2), 'keydown', 'Enter')
    assert.dom(row(3)).hasAria('expanded', 'true', 'West opens')
    assert.dom('.lt-grid').hasAria('rowcount', '6')
    await triggerKeyEvent(cell(3, 2), 'keydown', 'Enter')
    assert.dom(row(3)).hasAria('expanded', 'false', 'West closes')
    await a11yAuditChecked()
  })

  test('tree data: parent rows have a toggle and the value, leaf rows a level only', async function (assert) {
    await render(
      <template>
        <LatticeGrid
          @data={{TREE}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @tableOptions={{treeOptions}}
          @label="Folders"
          @rowHeight={{32}}
          as |g|
        >
          <SaleColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAttribute('role', 'treegrid').hasAria('rowcount', '3')
    assert.dom(row(2)).hasAria('level', '1').hasAria('expanded', 'false')
    assert.dom(`${cell(2, 1)} .lt-group-toggle`).exists()
    assert.dom(cell(2, 1)).hasText('Root A', 'a tree row shows its value, not a group label')
    assert.dom(row(3)).hasAria('level', '1').doesNotHaveAria('expanded')
    assert.dom(`${cell(3, 1)} .lt-group-toggle`).doesNotExist()

    await click(`${cell(2, 1)} .lt-group-toggle`)
    assert.dom(row(3)).hasAria('level', '2').hasAria('expanded', 'false')
    assert.dom(cell(3, 1)).hasText('Child A1')
    await focus(cell(3, 1))
    await triggerKeyEvent(cell(3, 1), 'keydown', 'Enter')
    assert.dom(row(4)).hasAria('level', '3')
    assert.dom(cell(4, 1)).hasText('Leaf')
    assert.strictEqual(findAll('.lt-body .lt-row').length, 5)
    assert.strictEqual(find(cell(3, 3))?.textContent?.trim(), '2', 'a tree row is not aggregated')
    await a11yAuditChecked()
  })

  test('sticky group rows: the open group row stays at the top while its rows scroll', async function (assert) {
    // 5 regions of 20 rows, all open: Region 1 is row index 21, its rows are 22 to 41.
    const sales = manySales(5, 20)
    const open = { grouping: ['region'], expanded: true }
    await render(
      <template>
        <LatticeGrid
          @data={{sales}}
          @getRowId={{saleId}}
          @features={{rowFeatures}}
          @initialState={{open}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SaleColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const scroller = find('.lt-scroller') as HTMLElement
    // The test container can scale the page: compare in CSS px.
    const scale = scroller.getBoundingClientRect().height / scroller.offsetHeight
    const top = () => scroller.getBoundingClientRect().top / scale + 32
    const groupTop = () => find(row(23))!.getBoundingClientRect().top / scale

    await scrollTo(scroller, 0, 25 * 32)
    assert.strictEqual(findAll(row(23)).length, 1, 'one element for the group row')
    assert.dom(`${row(23)} .lt-group-label`).hasText('Region 1 (20)')
    assert.dom(row(23)).hasAttribute('data-sticky')
    assert.true(
      Math.abs(groupTop() - top()) < 1,
      `the group row is under the header (${groupTop() - top()})`,
    )

    await scrollTo(scroller, 0, 41 * 32 + 16)
    assert.true(
      Math.abs(groupTop() - (top() - 16)) < 1,
      `the end of the group pushes the group row up (${groupTop() - top()})`,
    )

    await scrollTo(scroller, 0, 10 * 32)
    assert.true(
      Math.abs(groupTop() - (top() + 11 * 32)) < 1,
      `above the view top, the row is in its place (${groupTop() - top()})`,
    )
    await a11yAuditChecked()
  })
})
