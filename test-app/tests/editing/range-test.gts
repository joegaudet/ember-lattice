// Editing: range selection on the engine cell selection, and the status bar data (plan section 7).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, focus, render, triggerEvent, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridHarness } from '@ember-lattice/test-support'
import { rangeSummary } from '@ember-lattice/editing'
import { ember } from '@harnessed-ts/ember'
import { makeEditTable } from 'test-app/editing/fixtures'

const ROW_H = 32
const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const selected = () =>
  findAll('.lt-body [role="gridcell"][aria-selected="true"]').map(
    c =>
      `${Number(c.closest('[role="row"]')!.getAttribute('aria-rowindex')) - 2}:${c.getAttribute('data-column-id')}`,
  )
type Mods = { ctrlKey?: boolean; shiftKey?: boolean }
const key = (target: Element, k: string, mods: Mods = {}) =>
  triggerKeyEvent(target, 'keydown', k, mods)
const press = (target: Element, mods: Mods = {}) =>
  triggerEvent(target, 'mousedown', { button: 0, ...mods })

module('Editing | range selection', function (hooks) {
  setupRenderingTest(hooks)

  test('Shift+arrows extend a range from the active cell; aria-selected marks its cells', async function (assert) {
    const { table } = makeEditTable()
    await render(
      <template>
        <style>
          .lt-cell[aria-selected="true"] {
            background: var(--lt-range-bg);
            box-shadow: inset 0 0 0 0 1px var(--lt-range-border);
          }
        </style>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} />
      </template>,
    )
    assert.dom('[role="grid"]').hasAttribute('aria-multiselectable', 'true')
    await focus(cell(1, 'name'))
    await key(cell(1, 'name'), 'ArrowRight')
    assert.deepEqual(selected(), ['1:qty'], 'a move makes the new cell the range')
    await key(cell(1, 'qty'), 'ArrowDown', { shiftKey: true })
    await key(cell(1, 'qty'), 'ArrowRight', { shiftKey: true })
    assert.deepEqual(selected(), ['1:qty', '1:due', '2:qty', '2:due'])
    assert.dom(cell(1, 'qty')).isFocused('the active cell stays')
    assert.dom(cell(0, 'qty')).hasAttribute('aria-selected', 'false')
    const bg = getComputedStyle(cell(2, 'due')).backgroundColor
    assert.notStrictEqual(bg, getComputedStyle(cell(3, 'due')).backgroundColor, '--lt-range-bg')
    await a11yAuditChecked()
  })

  test('Shift+click extends, Ctrl+click adds a range, and Ctrl+A selects all cells', async function (assert) {
    const { table } = makeEditTable(3)
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} /></template>,
    )
    await press(cell(0, 'name'))
    await press(cell(1, 'qty'), { shiftKey: true })
    assert.deepEqual(selected(), ['0:name', '0:qty', '1:name', '1:qty'])
    await press(cell(2, 'done'), { ctrlKey: true })
    assert.deepEqual(selected(), ['0:name', '0:qty', '1:name', '1:qty', '2:done'])
    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'A', { ctrlKey: true })
    assert.strictEqual(table.getSelectedCellCount(), 3 * 6, 'all cells, also the ones not rendered')
    await a11yAuditChecked()
  })

  test('the harness reads a range; rangeSummary gives the count, sum and average', async function (assert) {
    const { table } = makeEditTable()
    const grid = GridHarness.named(ember(), 'Items')
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} />
        {{#let (rangeSummary table) as |sum|}}
          <output>{{sum.count}} cells, sum {{sum.sum}}, average {{sum.average}}</output>
        {{/let}}
      </template>,
    )
    await focus(cell(0, 'qty'))
    await key(cell(0, 'qty'), 'ArrowDown', { shiftKey: true })
    await key(cell(0, 'qty'), 'ArrowDown', { shiftKey: true })
    assert.dom('output').hasText('3 cells, sum 60, average 20')
    assert.true(await grid.cell(2, 'qty').isInRange())
    assert.false(await grid.cell(3, 'qty').isInRange())
    await key(cell(0, 'qty'), 'ArrowLeft', { shiftKey: true })
    assert.dom('output').hasText('6 cells, sum 60, average 20', 'text cells count, not sum')
    await a11yAuditChecked()
  })

  test('data-range-edge lists the logical edges of the range that a cell sits on', async function (assert) {
    const { table } = makeEditTable()
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{ROW_H}} /></template>,
    )
    await focus(cell(1, 'qty'))
    await key(cell(1, 'qty'), 'ArrowDown', { shiftKey: true })
    await key(cell(1, 'qty'), 'ArrowDown', { shiftKey: true })
    await key(cell(1, 'qty'), 'ArrowRight', { shiftKey: true })
    assert.dom(cell(1, 'qty')).hasAttribute('data-range-edge', 'block-start inline-start')
    assert.dom(cell(1, 'due')).hasAttribute('data-range-edge', 'block-start inline-end')
    assert.dom(cell(2, 'qty')).hasAttribute('data-range-edge', 'inline-start')
    assert.dom(cell(3, 'due')).hasAttribute('data-range-edge', 'block-end inline-end')
    assert.dom(cell(0, 'qty')).doesNotHaveAttribute('data-range-edge')
    await key(cell(1, 'qty'), 'ArrowLeft')
    assert
      .dom(cell(1, 'name'))
      .hasAttribute('data-range-edge', 'block-start block-end inline-start inline-end', 'one cell')
    await a11yAuditChecked()
  })
})
