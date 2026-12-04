// LatticeGrid: the DOM and ARIA of docs/prd/2026-12-01-m2-grid-contract/index.html, section 2.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render, waitUntil } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeTable } from 'test-app/grid/fixtures'
import DemoGrid from 'test-app/grid/demo-grid'

module('Grid | render', function (hooks) {
  setupRenderingTest(hooks)

  test('renders the headers and the rows with the ARIA of a grid', async function (assert) {
    const table = makeTable({ rowCount: 5, colCount: 3 })
    await render(
      <template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>,
    )

    assert
      .dom('.lt-grid')
      .hasAttribute('role', 'grid')
      .hasAria('label', 'Orders')
      .hasAria('rowcount', '6', 'the data rows plus the header row')
      .hasAria('colcount', '3')
    assert.dom('.lt-grid-root').doesNotHaveAttribute('role')
    assert.dom('.lt-grid-root > .lt-grid').exists('the root holds the grid')
    assert.dom('.lt-grid-root > .lt-overlay').exists('and the overlay, outside role=grid')
    assert.dom('.lt-grid .lt-overlay').doesNotExist()
    assert.dom('.lt-grid > .lt-scroller').doesNotHaveAttribute('tabindex')
    assert.dom('.lt-header').hasAttribute('role', 'rowgroup')
    assert.dom('.lt-body').hasAttribute('role', 'rowgroup')
    assert.dom('.lt-header-row').hasAttribute('role', 'row').hasAria('rowindex', '1')

    const headers = findAll('.lt-header-cell')
    assert.deepEqual(
      headers.map(h => h.querySelector('.lt-header-label')?.textContent?.trim()),
      ['Column 0', 'Column 1', 'Column 2'],
    )
    assert.deepEqual(
      headers.map(h => [h.getAttribute('role'), h.getAttribute('aria-colindex')]),
      [
        ['columnheader', '1'],
        ['columnheader', '2'],
        ['columnheader', '3'],
      ],
    )
    assert.dom(headers[0]).hasAttribute('data-column-id', 'c0').hasStyle({ width: '100px' })

    const rows = findAll('.lt-body .lt-row')
    assert.deepEqual(
      rows.map(r => r.getAttribute('aria-rowindex')).sort(),
      ['2', '3', '4', '5', '6'],
      'each data row has its 1-based index after the header row',
    )
    const row = find('.lt-body .lt-row[aria-rowindex="3"]')!
    assert.dom(row).hasAttribute('role', 'row').hasAttribute('data-row-id', 'r1')
    assert.deepEqual(
      [...row.querySelectorAll('.lt-cell')].map(c => [
        c.getAttribute('role'),
        c.getAttribute('aria-colindex'),
        c.getAttribute('data-column-id'),
        c.textContent?.trim(),
      ]),
      [
        ['gridcell', '1', 'c0', '1'],
        ['gridcell', '2', 'c1', '1:1'],
        ['gridcell', '3', 'c2', '1:2'],
      ],
    )
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'the grid has one tab stop')
    assert
      .dom('.lt-row[aria-rowindex="2"] [aria-colindex="1"]')
      .hasAttribute('tabindex', '0', 'the first data cell is the active cell')
    await a11yAuditChecked()
  })

  test('the demo: 100k rows, 51 columns, selection, pinning, a group and full cells', async function (assert) {
    await render(<template><DemoGrid /></template>)
    assert.dom('.lt-grid').hasAria('rowcount', '100002').hasAria('colcount', '51')
    assert.dom('.lt-header-row').exists({ count: 2 })
    assert
      .dom('.lt-row[aria-rowindex="3"] [data-column-id="c2"] .demo-badge')
      .hasText('0:2', 'a full cell renders its component')
    assert
      .dom('.lt-row[aria-rowindex="3"] [data-column-id="c49"]')
      .hasAttribute('data-pinned', 'end')
    await a11yAuditChecked()
  })

  test('with no @rowHeight, the rows take the computed --lt-row-height', async function (assert) {
    const table = makeTable({ rowCount: 20, colCount: 2 })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Orders" style="--lt-row-height: 40px" />
      </template>,
    )
    await waitUntil(() =>
      find('.lt-row[aria-rowindex="3"]')?.getAttribute('style')?.includes('translateY(40px)'),
    )
    assert.dom('.lt-header-row').hasStyle({ height: '40px' })
    assert.dom('.lt-row[aria-rowindex="3"]').hasStyle({ height: '40px' })
    await a11yAuditChecked()
  })

  test('the root has the direction of the grid, so the overlay has it too', async function (assert) {
    const table = makeTable({ rowCount: 3, colCount: 2 })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} dir="rtl" />
      </template>,
    )
    await waitUntil(() => find('.lt-grid-root')?.getAttribute('dir'))
    assert.dom('.lt-grid-root').hasAttribute('dir', 'rtl')
    assert.strictEqual(getComputedStyle(find('.lt-overlay')!).direction, 'rtl')
    await a11yAuditChecked()
  })

  test('an LTR grid in an RTL page keeps LTR on the root', async function (assert) {
    const table = makeTable({ rowCount: 3, colCount: 2 })
    await render(
      <template>
        <div dir="rtl">
          <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} dir="ltr" />
        </div>
      </template>,
    )
    await waitUntil(() => find('.lt-grid-root')?.getAttribute('dir'))
    assert.dom('.lt-grid-root').hasAttribute('dir', 'ltr')
    assert.strictEqual(getComputedStyle(find('.lt-overlay')!).direction, 'ltr')
    await a11yAuditChecked()
  })

  test('an empty table renders the headers and one tab stop', async function (assert) {
    const table = makeTable({ rowCount: 0, colCount: 3 })
    await render(
      <template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>,
    )
    assert.dom('.lt-grid').hasAria('rowcount', '1')
    assert.dom('.lt-body .lt-row').doesNotExist()
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    assert.dom('.lt-header-cell[data-column-id="c0"]').hasAttribute('tabindex', '0')
    await a11yAuditChecked()
  })
})
