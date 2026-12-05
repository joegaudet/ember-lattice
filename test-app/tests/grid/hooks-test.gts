// LatticeGrid: the hooks that other tracks need (contract section 11): the range on the context
// menu API, the header label slot, the row header role, the scoped row editor, the long press
// timer and the column type format.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, focus, render, triggerEvent, triggerKeyEvent } from '@ember/test-helpers'
import type { TOC } from '@ember/component/template-only'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type {
  GridColumn,
  GridContextMenuApi,
  GridContextTarget,
  GridRow,
  GridRowModel,
} from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import ItemColumns from 'test-app/editing/item-columns'
import { EditableItems, itemId, keepRanges, rangeFeatures } from 'test-app/editing/fixtures'
import {
  cellSelectionFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'

const row = (ariaRow: number) => `.lt-body .lt-row[aria-rowindex="${ariaRow}"]`
const body = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`

function rangeTable() {
  return constructTable({
    features: tableFeatures({
      coreReactivityFeature: emberReactivityBindings(),
      cellSelectionFeature,
    }),
    columns: [
      { id: 'a', header: 'A', accessorFn: (r: { i: number }) => `a${r.i}` },
      { id: 'b', header: 'B', accessorFn: (r: { i: number }) => `b${r.i}` },
    ],
    data: Array.from({ length: 4 }, (_, i) => ({ i })),
    getRowId: (r: { i: number }) => `r${r.i}`,
  })
}

/** The shape of a `@ember-lattice/column-types` type that the grid reads. */
const numberType = {
  name: 'number',
  format: (value: unknown, locale?: string) => new Intl.NumberFormat(locale).format(Number(value)),
}

const rangeText = (menu: GridContextMenuApi) =>
  menu.selection
    .map(r => `${r.minRowIndex}-${r.maxRowIndex}/${r.minColumnIndex}-${r.maxColumnIndex}`)
    .join(' ')

module('Grid | hooks', function (hooks) {
  setupRenderingTest(hooks)

  test('the context menu API has the selection: engine ranges and the @rowModel range', async function (assert) {
    const table = rangeTable()
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Engine">
          <:contextMenu as |menu|>
            {{#if menu.target}}<p class="engine-range">{{rangeText menu}}</p>{{/if}}
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    await focus(body(2, 1))
    await triggerKeyEvent(body(2, 1), 'keydown', 'ArrowDown', { shiftKey: true })
    await triggerKeyEvent(body(2, 1), 'keydown', 'ArrowRight', { shiftKey: true })
    await triggerKeyEvent(body(2, 1), 'keydown', 'F10', { shiftKey: true })
    assert.dom('.engine-range').hasText('0-1/0-1', 'the engine range')
    await a11yAuditChecked()
  })

  test('with @rowModel, the selection is the grid range', async function (assert) {
    const table = rangeTable()
    const model: GridRowModel = {
      rowCount: 4,
      displayCount: 4,
      rowAt: (index: number) => table.getRowModel().rows[index] as GridRow | undefined,
      setRange: () => {},
    }
    await render(
      <template>
        <LatticeGrid @table={{table}} @rowModel={{model}} @label="Server">
          <:contextMenu as |menu|>
            {{#if menu.target}}<p class="server-range">{{rangeText menu}}</p>{{/if}}
          </:contextMenu>
        </LatticeGrid>
      </template>,
    )
    await focus(body(3, 2))
    await triggerKeyEvent(body(3, 2), 'keydown', 'ArrowDown', { shiftKey: true })
    await triggerKeyEvent(body(3, 2), 'keydown', 'ArrowDown', { shiftKey: true })
    await triggerKeyEvent(body(3, 2), 'keydown', 'ContextMenu')
    assert.dom('.server-range').hasText('1-3/1-1', 'the range of the grid')
    await a11yAuditChecked()
  })

  test('meta.lattice.headerLabel replaces the label; a click in it does not sort', async function (assert) {
    const Label: TOC<{ Args: { column: GridColumn; label: string } }> = <template>
      <button type="button" class="edit-label" tabindex="-1">Edit {{@label}}</button>
    </template>
    const data = demoRows(3)
    const columnArgs = { 0: { headerLabel: Label } }
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="Labels" as |g|>
          <DemoColumns @g={{g}} @count={{2}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    const header = '.lt-header-cell[data-column-id="c0"]'
    assert.dom(`${header} .lt-header-label .edit-label`).hasText('Edit Column 0')
    assert.dom(`${header} .lt-header-label`).hasText('Edit Column 0', 'no text label beside it')
    assert.dom('.lt-header-cell[data-column-id="c1"] .lt-header-label').hasText('Column 1')
    await click('.edit-label')
    assert.dom(header).hasAria('sort', 'none', 'no sort')
    await focus(header)
    await triggerKeyEvent(header, 'keydown', 'F2')
    assert.dom('.edit-label').isFocused('F2 goes into the label')
    await triggerKeyEvent('.edit-label', 'keydown', 'Escape')
    assert.dom(header).isFocused('Escape goes back')
    await a11yAuditChecked()
  })

  test('the row number cells are row headers', async function (assert) {
    const data = demoRows(5)
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="Numbers" as |g|>
          <DemoColumns @g={{g}} @count={{2}} @rowNumbers={{true}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(body(2, 1)).hasAttribute('role', 'rowheader').hasText('1')
    assert.dom(body(2, 2)).hasAttribute('role', 'gridcell')
    await click(body(3, 1))
    assert.dom(body(3, 1)).isFocused().hasAttribute('tabindex', '0')
    await triggerKeyEvent(body(3, 1), 'keydown', 'ArrowRight')
    assert.dom(body(3, 2)).isFocused('the keys work from a row header')
    await a11yAuditChecked()
  })

  test('the grid harness finds a row header cell', async function (assert) {
    const data = demoRows(5)
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{demoRowId}} @label="Numbers" as |g|>
          <DemoColumns @g={{g}} @count={{2}} @rowNumbers={{true}} />
        </LatticeGrid>
      </template>,
    )
    const grid = GridHarness.named(ember(), 'Numbers')
    assert.strictEqual(await grid.cell(2, 'Row').text(), '3')
    await grid.cell(1, 'Row').click()
    assert.deepEqual(await grid.activeCell(), { rowIndex: 1, column: '__lattice_row_number' })
    await grid.press('ArrowDown', { shiftKey: false })
    assert.deepEqual(await grid.activeCell(), { rowIndex: 2, column: '__lattice_row_number' })
    await a11yAuditChecked()
  })

  test('the row editor goes over the row of this grid, not a row of a nested grid', async function (assert) {
    const inner = demoRows(5)
    const Nested: TOC<{ Args: { row: GridRow } }> = <template>
      <LatticeGrid
        @data={{inner}}
        @getRowId={{demoRowId}}
        @label="Inner"
        @rowHeight={{32}}
        style="block-size: 220px"
        as |g|
      >
        <DemoColumns @g={{g}} @count={{2}} />
      </LatticeGrid>
    </template>
    const items = new EditableItems(5)
    const editing = new EditController({ onCellEdit: items.onCellEdit, rowEdit: true })
    await render(
      <template>
        <div style="block-size: 600px; display: flex; flex-direction: column">
          <LatticeGrid
            @data={{items.rows}}
            @getRowId={{itemId}}
            @features={{rangeFeatures}}
            @tableOptions={{keepRanges}}
            @label="Outer"
            @rowHeight={{32}}
            @editing={{editing}}
            @detailRow={{Nested}}
            as |g|
          >
            <ItemColumns @g={{g}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    await click(`[aria-label="Outer"] ${row(2)} .lt-detail-toggle`)
    assert.dom('[aria-label="Inner"]').exists('the nested grid renders')
    const outerRow = `[aria-label="Outer"] > .lt-scroller > .lt-sizer > .lt-body > .lt-row[aria-rowindex="4"]`
    const target = `${outerRow} > [data-column-id="name"]`
    await focus(target)
    await triggerKeyEvent(target, 'keydown', 'Enter')
    const editor = find('.lt-row-editor')!.getBoundingClientRect()
    const box = find(outerRow)!.getBoundingClientRect()
    assert.true(Math.abs(editor.top - box.top) < 1, 'the editor is over the outer row')
    await triggerKeyEvent('.lt-row-editor', 'keydown', 'Escape')
    await a11yAuditChecked()
  })

  test('a browser contextmenu during a long press ends the press: one request', async function (assert) {
    const data = demoRows(10)
    const seen: GridContextTarget[] = []
    const onMenu = (target: GridContextTarget) => seen.push(target)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Touch"
          @rowHeight={{32}}
          @onCellContextMenu={{onMenu}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    const touch = { pointerType: 'touch', pointerId: 9, isPrimary: true, button: 0 }
    await triggerEvent(body(4, 2), 'pointerdown', { ...touch, clientX: 10, clientY: 10 })
    // Android sends its own contextmenu before the 500 ms timer ends.
    await triggerEvent(body(4, 2), 'contextmenu', { clientX: 10, clientY: 10 })
    await new Promise(resolve => setTimeout(resolve, 700))
    await triggerEvent(body(4, 2), 'pointerup', { ...touch, clientX: 10, clientY: 10 })
    assert.strictEqual(seen.length, 1, 'the menu opens once')
    await a11yAuditChecked()
  })

  test('a column with meta.columnType shows type.format(value, @locale)', async function (assert) {
    const table = constructTable({
      features: tableFeatures({ coreReactivityFeature: emberReactivityBindings() }),
      columns: [
        {
          id: 'amount',
          header: 'Amount',
          accessorFn: (r: { n: number }) => r.n,
          meta: { columnType: numberType },
        },
        {
          id: 'own',
          header: 'Own',
          accessorFn: (r: { n: number }) => r.n,
          meta: { columnType: numberType, lattice: { format: () => 'mine' } },
        },
      ],
      data: [{ n: 1234.5 }],
    })
    await render(
      <template><LatticeGrid @table={{table}} @label="Typed" @locale="de-DE" /></template>,
    )
    assert.dom(body(2, 1)).hasText('1.234,5')
    assert.dom(body(2, 2)).hasText('mine', 'meta.lattice.format wins')
    await a11yAuditChecked()
  })
})
