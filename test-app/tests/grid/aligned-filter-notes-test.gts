// LatticeGrid: aligned grids, the external filter and cell notes (contract section 11).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  find,
  findAll,
  focus,
  render,
  scrollTo,
  settled,
  triggerEvent,
  waitUntil,
} from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumn, GridRow } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import { demoTable } from 'test-app/grid/table-of'

const main = '[aria-label="Main"]'
const totals = '[aria-label="Totals"]'
const head = (grid: string, id: string) => `${grid} .lt-header-cell[data-column-id="${id}"]`
const body = (ariaRow: number, col: number) =>
  `.lt-body .lt-row[aria-rowindex="${ariaRow}"] > [aria-colindex="${col}"]`

class Filter {
  @tracked min = 0
  passes = (row: GridRow) => (row.original as { index: number }).index >= this.min
}

module('Grid | aligned grids', function (hooks) {
  setupRenderingTest(hooks)

  test('two grids with one @aligned handle share scroll, sizes, order and visibility', async function (assert) {
    const top = demoRows(50)
    const bottom = demoRows(1)
    const topHost = LatticeGrid.stateHost()
    const bottomHost = LatticeGrid.stateHost()
    const align = LatticeGrid.alignment()
    await render(
      <template>
        <div style="inline-size: 500px">
          <div style="block-size: 200px">
            <LatticeGrid
              @data={{top}}
              @getRowId={{demoRowId}}
              @stateHost={{topHost}}
              @label="Main"
              @aligned={{align}}
              as |g|
            >
              <DemoColumns @g={{g}} @count={{12}} />
            </LatticeGrid>
          </div>
          <div style="block-size: 100px">
            <LatticeGrid
              @data={{bottom}}
              @getRowId={{demoRowId}}
              @stateHost={{bottomHost}}
              @label="Totals"
              @aligned={{align}}
              as |g|
            >
              <DemoColumns @g={{g}} @count={{12}} />
            </LatticeGrid>
          </div>
        </div>
      </template>,
    )
    const topTable = demoTable(topHost)
    const bottomTable = demoTable(bottomHost)
    topTable.setColumnSizing(old => ({ ...old, c1: 180 }))
    await waitUntil(() => (find(head(totals, 'c1')) as HTMLElement | null)?.offsetWidth === 180)
    assert.strictEqual(
      bottomTable.atoms.columnSizing.get()['c1'],
      180,
      'the size goes to the other table',
    )

    bottomTable.setColumnOrder([
      'c2',
      'c0',
      'c1',
      ...Array.from({ length: 9 }, (_, i) => `c${i + 3}`),
    ])
    await waitUntil(
      () =>
        (find(`${main} .lt-header-cell[aria-colindex="1"]`) as HTMLElement | null)?.dataset[
          'columnId'
        ] === 'c2',
    )
    assert.dom(`${main} .lt-header-cell[aria-colindex="1"]`).hasAttribute('data-column-id', 'c2')

    topTable.setColumnVisibility({ c0: false })
    await waitUntil(() => !find(head(totals, 'c0')))
    assert.dom(head(totals, 'c0')).doesNotExist('a hidden column hides in both')

    await scrollTo(`${main} .lt-scroller`, 300, 0)
    await waitUntil(() => find(`${totals} .lt-scroller`)!.scrollLeft === 300)
    await scrollTo(`${totals} .lt-scroller`, 120, 0)
    await waitUntil(() => find(`${main} .lt-scroller`)!.scrollLeft === 120)
    assert.strictEqual(find(`${main} .lt-scroller`)!.scrollLeft, 120, 'the scroll goes both ways')
    await a11yAuditChecked()
  })
  test('a grid that clamps the scroll does not pull the other grid back', async function (assert) {
    const top = demoRows(50)
    const bottom = demoRows(1)
    const align = LatticeGrid.alignment()
    await render(
      <template>
        <div style="inline-size: 500px">
          <div style="block-size: 200px">
            <LatticeGrid
              @data={{top}}
              @getRowId={{demoRowId}}
              @label="Main"
              @aligned={{align}}
              as |g|
            >
              <DemoColumns @g={{g}} @count={{13}} />
            </LatticeGrid>
          </div>
          <div style="block-size: 100px">
            <LatticeGrid
              @data={{bottom}}
              @getRowId={{demoRowId}}
              @label="Totals"
              @aligned={{align}}
              as |g|
            >
              <DemoColumns @g={{g}} @count={{12}} />
            </LatticeGrid>
          </div>
        </div>
      </template>,
    )
    const scroller = find(`${main} .lt-scroller`)!
    const end = scroller.scrollWidth - scroller.clientWidth
    await scrollTo(`${main} .lt-scroller`, end, 0)
    await new Promise(resolve => setTimeout(resolve, 300))
    await settled()
    assert.true(
      Math.abs(scroller.scrollLeft - end) < 1,
      `the main grid stays at its end (${scroller.scrollLeft} of ${end})`,
    )
    await a11yAuditChecked()
  })
})

module('Grid | external filter', function (hooks) {
  setupRenderingTest(hooks)

  test('@externalFilter hides the rows that fail; tracked state filters again', async function (assert) {
    const data = demoRows(10)
    const filter = new Filter()
    filter.min = 6
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Filtered"
          @rowHeight={{32}}
          @externalFilter={{filter.passes}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAria('rowcount', '5', '4 rows and the header row')
    assert.dom(body(2, 1)).hasText('6')
    assert.dom('.lt-live [data-live="count"]').hasText('4 rows')
    filter.min = 8
    await waitUntil(() => find('.lt-grid')!.getAttribute('aria-rowcount') === '3')
    assert.dom(body(2, 1)).hasText('8')
    await a11yAuditChecked()
  })
})

module('Grid | notes', function (hooks) {
  setupRenderingTest(hooks)

  test('@notes marks cells; hover or focus shows the note outside role=grid', async function (assert) {
    const data = demoRows(5)
    const notes = {
      noteAt: (rowId: string, columnId: string) =>
        rowId === 'r1' && columnId === 'c1' ? 'Check this value' : undefined,
    }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Notes"
          @rowHeight={{32}}
          @notes={{notes}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(body(3, 2)).hasAttribute('data-note')
    assert.strictEqual(findAll('.lt-cell[data-note]').length, 1, 'one cell has a note')
    assert.dom('.lt-note').doesNotExist()
    await triggerEvent(body(3, 2), 'mouseover')
    assert.dom('.lt-grid-root > .lt-note').hasAttribute('role', 'note').hasText('Check this value')
    assert.dom('[role="grid"] .lt-note').doesNotExist()
    const id = find('.lt-note')!.id
    assert.dom(body(3, 2)).hasAttribute('aria-describedby', id)
    const note = find('.lt-note')!.getBoundingClientRect()
    const cell = find(body(3, 2))!.getBoundingClientRect()
    assert.true(Math.abs(note.top - cell.bottom) < 2, 'under the cell')
    await triggerEvent(body(3, 2), 'mouseout', { relatedTarget: find(body(4, 2)) })
    assert.dom('.lt-note').doesNotExist('it hides when the pointer leaves')
    await focus(body(3, 2))
    assert.dom('.lt-note').hasText('Check this value', 'focus shows it')
    await a11yAuditChecked()
  })

  test('a cell with a tooltip and a note shows both, with no overlap', async function (assert) {
    const data = demoRows(5)
    const columnArgs = { 1: { tooltip: () => 'The tooltip' } }
    const notes = {
      noteAt: (rowId: string, columnId: string) =>
        rowId === 'r1' && columnId === 'c1' ? 'The note' : undefined,
    }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Both"
          @rowHeight={{32}}
          @notes={{notes}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    await triggerEvent(body(3, 2), 'mouseover')
    assert.dom('.lt-tooltip').hasText('The tooltip')
    assert.dom('.lt-note').hasText('The note')
    const tip = find('.lt-tooltip')!.getBoundingClientRect()
    const note = find('.lt-note')!.getBoundingClientRect()
    assert.true(
      note.top >= tip.bottom - 2 && note.top <= tip.bottom + 2,
      `the note is under the tooltip (tooltip ${tip.top}-${tip.bottom}, note ${note.top})`,
    )
    const ids = find(body(3, 2))!.getAttribute('aria-describedby')!.split(' ')
    assert.strictEqual(ids.length, 2, 'the cell names both')
    await a11yAuditChecked()
  })

  test('meta.lattice.cellDescription and cellInvalid: the grid merges the description with the note', async function (assert) {
    const describe = (row: GridRow, column: GridColumn) =>
      row.id === 'r1' ? `Out of stock (${column.id})` : undefined
    const invalid = (row: GridRow) => row.id === 'r1'
    const data = demoRows(5)
    const columnArgs = { 1: { cellDescription: describe, cellInvalid: invalid } }
    const notes = {
      noteAt: (rowId: string, columnId: string) =>
        rowId === 'r1' && columnId === 'c1' ? 'The note' : undefined,
    }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Described"
          @rowHeight={{32}}
          @notes={{notes}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    const description = (selector: string) =>
      (find(selector)!.getAttribute('aria-describedby') ?? '')
        .split(' ')
        .filter(Boolean)
        .map(id => document.getElementById(id)?.textContent?.trim())
    assert.dom(body(3, 2)).hasAria('invalid', 'true')
    assert.dom(body(2, 2)).doesNotHaveAria('invalid')
    assert.dom(body(3, 1)).doesNotHaveAria('invalid', 'only the column with the hook')
    assert.deepEqual(description(body(3, 2)), ['Out of stock (c1)'])
    assert.dom(body(3, 2)).hasText('1:1', 'the description is not in the cell text')
    assert.dom(body(2, 2)).doesNotHaveAttribute('aria-describedby')
    await triggerEvent(body(3, 2), 'mouseover')
    assert.deepEqual(
      description(body(3, 2)),
      ['Out of stock (c1)', 'The note'],
      'an open note keeps the description',
    )
    await a11yAuditChecked()
  })
})
