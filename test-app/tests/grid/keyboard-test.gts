// LatticeGrid: one tab stop and the APG grid keys (docs/m2-grid-contract.md, section 3).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  doubleClick,
  find,
  findAll,
  focus,
  render,
  triggerKeyEvent,
  waitUntil,
} from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumn, GridRow } from '@ember-lattice/ember'
import GridStyles from 'test-app/grid/grid-styles'
import { makeTable } from 'test-app/grid/fixtures'

const ROW_H = 32
type Mods = { ctrlKey?: boolean; shiftKey?: boolean }

/** The active cell, as [aria-rowindex, aria-colindex], from DOM focus. */
const activeCell = () => {
  const el = document.activeElement
  return [
    Number(el?.closest('[role="row"]')?.getAttribute('aria-rowindex')),
    Number(el?.getAttribute('aria-colindex')),
  ]
}
const press = async (key: string, mods: Mods = {}) => {
  await triggerKeyEvent(document.activeElement!, 'keydown', key, mods)
}
const cellAt = (row: number, col: number) =>
  find(`.lt-row[aria-rowindex="${row}"] > [aria-colindex="${col}"]`)!

module('Grid | keyboard', function (hooks) {
  setupRenderingTest(hooks)

  test('the arrow keys, Home and End move the active cell and the one tab stop', async function (assert) {
    const table = makeTable({ rowCount: 100, colCount: 4 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{ROW_H}} />
      </template>,
    )
    await focus(cellAt(2, 1))
    await press('ArrowDown')
    assert.deepEqual(activeCell(), [3, 1], 'ArrowDown')
    await press('ArrowRight')
    assert.deepEqual(activeCell(), [3, 2], 'ArrowRight')
    await press('ArrowLeft')
    await press('ArrowLeft')
    assert.deepEqual(activeCell(), [3, 1], 'ArrowLeft stops at the first column')
    await press('End')
    assert.deepEqual(activeCell(), [3, 4], 'End')
    await press('Home')
    assert.deepEqual(activeCell(), [3, 1], 'Home')
    await press('ArrowUp')
    await press('ArrowUp')
    assert.deepEqual(activeCell(), [1, 1], 'ArrowUp goes to the header row')
    assert.dom(document.activeElement).hasAttribute('role', 'columnheader')
    await press('ArrowUp')
    assert.deepEqual(activeCell(), [1, 1], 'and stops there')
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await a11yAudit()
  })

  test('Ctrl+End and Ctrl+Home go to the last and the first cell, through the virtual range', async function (assert) {
    const table = makeTable({ rowCount: 10_000, colCount: 4 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{ROW_H}} />
      </template>,
    )
    await focus(cellAt(2, 1))
    await press('End', { ctrlKey: true })
    assert.deepEqual(activeCell(), [10_001, 4], 'Ctrl+End')
    assert.dom(document.activeElement).hasText('9999:3')
    await waitUntil(() => find('.lt-scroller')!.scrollTop > 0)
    const scroller = find('.lt-scroller')!.getBoundingClientRect()
    const cell = document.activeElement!.getBoundingClientRect()
    assert.true(cell.bottom <= scroller.bottom + 1, 'the last row is in view')
    await press('Home', { ctrlKey: true })
    assert.deepEqual(activeCell(), [1, 1], 'Ctrl+Home')
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await a11yAudit()
  })

  test('PageDown and PageUp move by the rows in view', async function (assert) {
    const table = makeTable({ rowCount: 1000, colCount: 2 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{ROW_H}} />
      </template>,
    )
    // 400 px of grid, 32 px of header: 11 whole rows in view.
    await focus(cellAt(2, 1))
    await press('PageDown')
    assert.deepEqual(activeCell(), [13, 1], 'PageDown')
    await press('PageUp')
    assert.deepEqual(activeCell(), [2, 1], 'PageUp')
    await a11yAudit()
  })

  test('in RTL, ArrowLeft and ArrowRight swap', async function (assert) {
    const table = makeTable({ rowCount: 10, colCount: 3 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{ROW_H}} dir="rtl" />
      </template>,
    )
    await focus(cellAt(2, 1))
    await press('ArrowLeft')
    assert.deepEqual(activeCell(), [2, 2], 'ArrowLeft goes to the inline end')
    await press('ArrowRight')
    assert.deepEqual(activeCell(), [2, 1], 'ArrowRight goes to the inline start')
    await a11yAudit()
  })

  test('Enter and a double click call @onCellActivate with the row and the column', async function (assert) {
    const table = makeTable({ rowCount: 10, colCount: 3 })
    const calls: string[] = []
    const onActivate = ({ row, column }: { row: GridRow; column: GridColumn }) =>
      calls.push(`${row.id}/${column.id}`)
    await render(
      <template>
        <GridStyles />
        <LatticeGrid
          @table={{table}}
          @label="Orders"
          @rowHeight={{ROW_H}}
          @onCellActivate={{onActivate}}
        />
      </template>,
    )
    await focus(cellAt(3, 2))
    await press('Enter')
    await doubleClick(cellAt(4, 3))
    assert.deepEqual(calls, ['r1/c1', 'r2/c2'])
    await a11yAudit()
  })
})
