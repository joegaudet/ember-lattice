// LatticeGrid: row selection, with a checkbox column and the keys of section 3.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import type { DemoTable } from 'test-app/grid/fixtures'
import { demoTable } from 'test-app/grid/table-of'

const row = (ariaRow: number) => `.lt-body .lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`
const selected = (table: DemoTable) => Object.keys(table.atoms.rowSelection.get()).sort()

module('Grid | row selection', function (hooks) {
  setupRenderingTest(hooks)

  test('the checkbox column selects a row, and the row has aria-selected', async function (assert) {
    const data = demoRows(10)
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
          <DemoColumns @g={{g}} @count={{2}} @selection={{true}} />
        </LatticeGrid>
      </template>,
    )
    const table = demoTable(host)
    assert.dom('.lt-grid').hasAria('multiselectable', 'true').hasAria('colcount', '3')
    const checkbox = `${cell(3, 1)} [role="checkbox"]`
    assert
      .dom(checkbox)
      .hasAttribute('tabindex', '-1', 'the checkbox is not a tab stop')
      .hasAria('label', 'Select row')
      .hasAria('checked', 'false')
    assert.dom(row(3)).hasAria('selected', 'false')
    await click(checkbox)
    assert.deepEqual(selected(table), ['r1'])
    assert.dom(row(3)).hasAria('selected', 'true')
    assert.dom(checkbox).hasAria('checked', 'true')
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await a11yAuditChecked()
  })

  test('a click on a checkbox moves the focus to its selection cell, so the arrow keys work', async function (assert) {
    const data = demoRows(10)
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
          <DemoColumns @g={{g}} @count={{2}} @selection={{true}} />
        </LatticeGrid>
      </template>,
    )
    const table = demoTable(host)
    await click(`${cell(4, 1)} [role="checkbox"]`)
    assert.deepEqual(selected(table), ['r2'])
    assert.strictEqual(document.activeElement, find(cell(4, 1)), 'the selection cell has focus')
    assert.dom(cell(4, 1)).hasAttribute('tabindex', '0', 'and is the tab stop')
    await triggerKeyEvent(document.activeElement!, 'keydown', 'ArrowRight')
    assert.strictEqual(document.activeElement, find(cell(4, 2)), 'ArrowRight moves on')
    await a11yAuditChecked()
  })

  test('Space toggles the row, Shift+Space selects it, Ctrl+A selects all rows', async function (assert) {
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
          <DemoColumns @g={{g}} @count={{2}} @selection={{true}} />
        </LatticeGrid>
      </template>,
    )
    const table = demoTable(host)
    await focus(cell(2, 2))
    await triggerKeyEvent(cell(2, 2), 'keydown', ' ')
    assert.deepEqual(selected(table), ['r0'], 'Space selects')
    await triggerKeyEvent(cell(2, 2), 'keydown', ' ')
    assert.deepEqual(selected(table), [], 'Space again clears')
    await triggerKeyEvent(cell(2, 2), 'keydown', ' ', { shiftKey: true })
    await triggerKeyEvent(cell(2, 2), 'keydown', ' ', { shiftKey: true })
    assert.deepEqual(selected(table), ['r0'], 'Shift+Space selects and does not clear')
    await triggerKeyEvent(cell(2, 2), 'keydown', 'A', { ctrlKey: true })
    assert.deepEqual(selected(table), ['r0', 'r1', 'r2', 'r3', 'r4'], 'Ctrl+A')
    assert.strictEqual(find(`${row(4)}`)?.getAttribute('aria-selected'), 'true')
    await a11yAuditChecked()
  })
})
