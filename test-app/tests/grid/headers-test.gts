// LatticeGrid: column visibility and header groups.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render, rerender } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import { demoTable } from 'test-app/grid/table-of'

const headerIds = (row = '.lt-header-row:last-child') =>
  findAll(`${row} .lt-header-cell`).map(h => h.getAttribute('data-column-id'))

module('Grid | headers', function (hooks) {
  setupRenderingTest(hooks)

  test('a hidden column is not rendered and not counted', async function (assert) {
    const data = demoRows(5)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @stateHost={{host}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    const table = demoTable(host)
    table.setColumnVisibility({ c1: false })
    await rerender()
    assert.deepEqual(headerIds(), ['c0', 'c2'])
    assert.dom('.lt-grid').hasAria('colcount', '2')
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="c1"]').doesNotExist()
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="c2"]').hasAria('colindex', '2')
    table.setColumnVisibility({})
    await rerender()
    assert.deepEqual(headerIds(), ['c0', 'c1', 'c2'], 'the column comes back')
    await a11yAuditChecked()
  })

  test('header groups give one header row each, and a group header has aria-colspan', async function (assert) {
    const data = demoRows(5)
    const groups = [{ header: 'Group A', size: 2 }]
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{4}} @groups={{groups}} />
        </LatticeGrid>
      </template>,
    )
    const rows = findAll('.lt-header .lt-header-row')
    assert.strictEqual(rows.length, 2, 'two header rows')
    assert.dom(rows[0]).hasAria('rowindex', '1')
    assert.dom(rows[1]).hasAria('rowindex', '2')
    assert.dom('.lt-grid').hasAria('rowcount', '7', 'five rows and two header rows')
    const group = find('.lt-header-row[aria-rowindex="1"] .lt-header-cell')!
    assert
      .dom(group)
      .hasText('Group A')
      .hasAria('colspan', '2')
      .hasAria('colindex', '1')
      .hasStyle({ width: '200px' })
    assert.strictEqual(
      findAll('.lt-header-row[aria-rowindex="1"] .lt-header-cell').length,
      1,
      'the columns with no group have a spacer, not an empty header',
    )
    assert.deepEqual(headerIds('.lt-header-row[aria-rowindex="2"]'), ['c0', 'c1', 'c2', 'c3'])
    assert.dom('.lt-body .lt-row[aria-rowindex="3"]').hasAttribute('data-row-id', 'r0')
    const groupRect = group.getBoundingClientRect()
    const leaf = find(
      '.lt-header-row[aria-rowindex="2"] [data-column-id="c0"]',
    )!.getBoundingClientRect()
    assert.true(
      Math.abs(groupRect.bottom - leaf.top) < 1,
      'the leaf header row is under the group row',
    )
    await a11yAuditChecked()
  })
})
