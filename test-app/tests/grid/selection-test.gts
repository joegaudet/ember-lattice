// LatticeGrid: row selection, with a checkbox column and the keys of section 3.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import GridStyles from 'test-app/grid/grid-styles'
import { makeTable } from 'test-app/grid/fixtures'

const row = (ariaRow: number) => `.lt-body .lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`
const selected = (table: ReturnType<typeof makeTable>) =>
  Object.keys(table.atoms.rowSelection.get()).sort()

module('Grid | row selection', function (hooks) {
  setupRenderingTest(hooks)

  test('the checkbox column selects a row, and the row has aria-selected', async function (assert) {
    const table = makeTable({ rowCount: 10, colCount: 2, before: [selectionColumn()] })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} />
      </template>,
    )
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
    await a11yAudit()
  })

  test('Space toggles the row, Shift+Space selects it, Ctrl+A selects all rows', async function (assert) {
    const table = makeTable({ rowCount: 5, colCount: 2, before: [selectionColumn()] })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} />
      </template>,
    )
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
    await a11yAudit()
  })
})
