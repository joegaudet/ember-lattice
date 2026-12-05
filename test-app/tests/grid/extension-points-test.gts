// LatticeGrid extension points (contract section 9): density, find, scroll to a cell, the side
// bar, the header slot, the floating filter row, the live region and the context menu hook.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { install } from '@harnessed-ts/qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  find,
  findAll,
  focus,
  render,
  rerender,
  settled,
  triggerEvent,
  triggerKeyEvent,
} from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import type { TOC } from '@ember/component/template-only'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumn, GridContextTarget, GridHeaderApi } from '@ember-lattice/ember'
import { on } from '@ember/modifier'
import { fn, array } from '@ember/helper'
import { createQuery, role } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import {
  cellSelectionFeature,
  constructTable,
  emberReactivityBindings,
  rowSelectionFeature,
  tableFeatures,
} from '@ember-lattice/core'

/** A table with both the row selection and the cell selection features. */
function bothSelections() {
  const features = tableFeatures({
    coreReactivityFeature: emberReactivityBindings(),
    rowSelectionFeature,
    cellSelectionFeature,
  })
  return constructTable({
    features,
    columns: [
      { id: 'a', header: 'A', accessorFn: (row: { i: number }) => `a${row.i}` },
      { id: 'b', header: 'B', accessorFn: (row: { i: number }) => `b${row.i}` },
    ],
    data: Array.from({ length: 4 }, (_, i) => ({ i })),
    getRowId: (row: { i: number }) => `r${row.i}`,
  })
}

install(QUnit)

const body = (ariaRow: number, col: number) =>
  `.lt-body .lt-row[aria-rowindex="${ariaRow}"] > [aria-colindex="${col}"]`

class Density {
  @tracked value: 'compact' | 'normal' | 'comfortable' = 'comfortable'
}

module('Grid | extension points', function (hooks) {
  setupRenderingTest(hooks)

  test('@density sets data-lt-density; the default is normal', async function (assert) {
    const data = demoRows(5)
    const density = new Density()
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="A"
          @density={{density.value}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="B" as |g|>
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid[aria-label="A"]').hasAttribute('data-lt-density', 'comfortable')
    assert.dom('.lt-grid[aria-label="B"]').hasAttribute('data-lt-density', 'normal')
    density.value = 'compact'
    await rerender()
    assert.dom('.lt-grid[aria-label="A"]').hasAttribute('data-lt-density', 'compact')
    await a11yAuditChecked()
  })

  test('@find puts data-find-match on the cells; scrollToCell moves the active cell to a row', async function (assert) {
    const data = demoRows(1000)
    const handle = LatticeGrid.stateHost()
    const findModel = {
      matchAt: (rowId: string, columnId: string) =>
        rowId === 'r1' && columnId === 'c1'
          ? ('current' as const)
          : rowId === 'r2' && columnId === 'c1'
            ? ('match' as const)
            : undefined,
    }
    await render(
      <template>
        <div style="block-size: 300px; display: grid">
          <LatticeGrid
            @data={{data}}
            @getRowId={{demoRowId}}
            @label="Find"
            @rowHeight={{32}}
            @find={{findModel}}
            @stateHost={{handle}}
            as |g|
          >
            <DemoColumns @g={{g}} @count={{3}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    assert.dom(body(3, 2)).hasAttribute('data-find-match', 'current')
    assert.dom(body(4, 2)).hasAttribute('data-find-match', 'match')
    assert.dom(body(2, 2)).doesNotHaveAttribute('data-find-match')
    assert.true(handle.scrollToCell('r900', 'c2'), 'the row is found')
    await settled()
    assert.dom(body(902, 3)).exists('the row is rendered')
    assert.dom(body(902, 3)).hasAttribute('tabindex', '0', 'it is the active cell')
    assert.false(handle.scrollToCell('nope', 'c2'), 'an unknown row')
    await a11yAuditChecked()
  })

  test('the sideBar block renders at the inline end of .lt-grid-root, outside role=grid', async function (assert) {
    const rows = demoRows(5)
    await render(
      <template>
        <LatticeGrid @data={{rows}} @getRowId={{demoRowId}} @label="Side">
          <:columns as |g|><DemoColumns @g={{g}} @count={{2}} /></:columns>
          <:sideBar><nav aria-label="Tools" class="tools">Tools</nav></:sideBar>
        </LatticeGrid>
      </template>,
    )
    const region = find('.lt-grid-root > .lt-side-bar-region')
    assert.ok(region, 'the region is a child of the root')
    assert.dom('.lt-side-bar-region .tools').exists()
    assert.notOk(find('.tools')!.closest('[role="grid"]'), 'outside the grid')
    assert.strictEqual(
      region!.previousElementSibling?.className.includes('lt-grid'),
      true,
      'after the grid',
    )
    await a11yAuditChecked()
  })

  test('meta.lattice.header renders in the header cell; a click in it does not sort', async function (assert) {
    const Slot: TOC<{ Args: { column: GridColumn } }> = <template>
      <button type="button" class="slot" tabindex="-1">{{@column.id}} menu</button>
    </template>
    const data = demoRows(5)
    const columnArgs = { 0: { headerEnd: Slot } }
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="Slot" as |g|>
          <DemoColumns @g={{g}} @count={{2}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-header-cell[data-column-id="c0"] .lt-header-slot .slot').hasText('c0 menu')
    assert.dom('.lt-header-cell[data-column-id="c1"] .lt-header-slot').doesNotExist()
    await click('.slot')
    assert.dom('.lt-header-cell[data-column-id="c0"]').hasAria('sort', 'none', 'no sort')
    // F2 on the header cell moves the focus into the slot; Escape goes back.
    await focus('.lt-header-cell[data-column-id="c0"]')
    await triggerKeyEvent('.lt-header-cell[data-column-id="c0"]', 'keydown', 'F2')
    assert.dom('.slot').isFocused()
    await triggerKeyEvent('.slot', 'keydown', 'Escape')
    assert.dom('.lt-header-cell[data-column-id="c0"]').isFocused()
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await a11yAuditChecked()
  })

  test('a header with a slot has the label as its name; the slot gets the grid API', async function (assert) {
    const Slot: TOC<{ Args: { column: GridColumn; grid: GridHeaderApi } }> = <template>
      <button
        type="button"
        class="slot"
        tabindex="-1"
        {{on "click" (fn @grid.autoSizeColumns (array @column.id))}}
      >{{@column.id}} menu</button>
    </template>
    const data = demoRows(5)
    const columnArgs = { 0: { headerEnd: Slot } }
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="Slot" as |g|>
          <DemoColumns @g={{g}} @count={{2}} @width={{400}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    const grid = GridHarness.named(ember(), 'Slot')
    // The slot button has its own name; the header name is the label only.
    await assert.harness(grid.header('Column 0')).isPresent()
    assert.strictEqual(
      await createQuery(ember(), [], role('columnheader', { name: 'Column 0' })).count(),
      1,
      'the accessible name of the header is its label',
    )
    await click('.slot')
    assert.true(
      (await grid.header('Column 0').width()) < 400,
      'the slot sizes its column through the grid API',
    )
    assert.strictEqual(
      await grid.header('Column 1').width(),
      400,
      'the other column keeps its size',
    )
    await a11yAuditChecked()
  })

  test('@floatingFilter adds a header row; aria-rowcount and the body row indexes count it', async function (assert) {
    const Floating: TOC<{ Args: { column: GridColumn } }> = <template>
      <input type="text" tabindex="-1" aria-label="Filter {{@column.id}}" class="ff" />
    </template>
    const data = demoRows(5)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Floating"
          @floatingFilter={{Floating}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAria('rowcount', '7', '5 rows and 2 header rows')
    assert.dom('.lt-header .lt-floating-row').hasAria('rowindex', '2')
    assert.dom('.lt-floating-row [role="gridcell"]').exists({ count: 2 })
    assert.dom('.lt-floating-row [data-column-id="c1"] input.ff').exists()
    assert.dom('.lt-body .lt-row[data-row-id="r0"]').hasAria('rowindex', '3')
    // The arrow keys go from the header row to the floating row, then to the body.
    await focus('.lt-header-cell[data-column-id="c0"]')
    await triggerKeyEvent('.lt-header-cell[data-column-id="c0"]', 'keydown', 'ArrowDown')
    assert.dom('.lt-floating-row [aria-colindex="1"]').isFocused()
    await triggerKeyEvent('.lt-floating-row [aria-colindex="1"]', 'keydown', 'Enter')
    assert.dom('.lt-floating-row [aria-colindex="1"] input').isFocused('Enter goes to the input')
    await triggerKeyEvent('.lt-floating-row [aria-colindex="1"] input', 'keydown', 'Escape')
    assert.dom('.lt-floating-row [aria-colindex="1"]').isFocused('Escape goes back')
    await triggerKeyEvent('.lt-floating-row [aria-colindex="1"]', 'keydown', 'ArrowDown')
    assert.dom(body(3, 1)).isFocused()
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await a11yAuditChecked()
  })

  test('the live region announces a sort change and the row count', async function (assert) {
    const data = demoRows(5)
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="Live" as |g|>
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid-root > .lt-live').hasAttribute('role', 'status')
    assert.notOk(find('.lt-live')!.closest('[role="grid"]'), 'outside the grid')
    assert.dom('.lt-live [data-live="count"]').hasText('5 rows')
    await click('.lt-header-cell[data-column-id="c1"]')
    assert.dom('.lt-live [data-live="message"]').hasText('Sorted by Column 1, ascending')
    await click('.lt-header-cell[data-column-id="c1"]')
    assert.dom('.lt-live [data-live="message"]').hasText('Sorted by Column 1, descending')
    await a11yAuditChecked()
  })

  test('a right click, Shift+F10 and the ContextMenu key call @onCellContextMenu once with the cell', async function (assert) {
    const data = demoRows(5)
    const calls: string[] = []
    const onMenu = (target: GridContextTarget) =>
      calls.push(`${target.row.id}/${target.column.id}/${target.keyboard ? 'key' : 'pointer'}`)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Menu"
          @onCellContextMenu={{onMenu}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    await triggerEvent(body(3, 2), 'contextmenu', { clientX: 5, clientY: 5 })
    assert.dom(body(3, 2)).hasAttribute('tabindex', '0', 'the cell is active')
    await focus(body(2, 1))
    await triggerKeyEvent(body(2, 1), 'keydown', 'F10', { shiftKey: true })
    // The browser fires contextmenu after Shift+F10: it must not call the hook again.
    await triggerEvent(body(2, 1), 'contextmenu', { clientX: 0, clientY: 0 })
    await triggerKeyEvent(body(2, 1), 'keydown', 'ContextMenu')
    assert.deepEqual(calls, ['r1/c1/pointer', 'r0/c0/key', 'r0/c0/key'])
    await a11yAuditChecked()
  })

  test('the contextMenu block renders in the overlay with the target', async function (assert) {
    const rows = demoRows(5)
    await render(
      <template>
        <LatticeGrid @data={{rows}} @getRowId={{demoRowId}} @label="Menu">
          <:columns as |g|><DemoColumns @g={{g}} @count={{2}} /></:columns>
          <:contextMenu as |menu|>
            {{#if menu.target}}
              <p class="menu-target">{{menu.target.row.id}} {{menu.target.column.id}}</p>
            {{/if}}
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    assert.dom('.menu-target').doesNotExist()
    await triggerEvent(body(4, 1), 'contextmenu', { clientX: 5, clientY: 5 })
    assert.dom('.lt-overlay .menu-target').hasText('r2 c0')
    await a11yAuditChecked()
  })

  test('Ctrl+A: with the cell selection on, it selects all cells and no rows (section 8)', async function (assert) {
    const table = bothSelections()
    await render(<template><LatticeGrid @table={{table}} @label="Both" /></template>)
    await focus(body(2, 1))
    await triggerKeyEvent(body(2, 1), 'keydown', 'A', { ctrlKey: true })
    assert.dom('.lt-body [role="gridcell"][aria-selected="true"]').exists({ count: 8 })
    assert.deepEqual(table.atoms.rowSelection.get(), {}, 'no row is selected')
    assert.dom('.lt-body .lt-row[aria-selected="true"]').doesNotExist()
    await a11yAuditChecked()
  })
})
