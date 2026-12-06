// LatticeGrid: sorting by a header click, Shift+click and Enter, with `aria-sort`.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import { demoTable } from 'test-app/grid/table-of'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`
const firstRowText = () =>
  find('.lt-body .lt-row[aria-rowindex="2"] [data-column-id="c0"]')?.textContent?.trim()

module('Grid | sorting', function (hooks) {
  setupRenderingTest(hooks)

  test('a header click sorts, and aria-sort shows the direction, with no write during render', async function (assert) {
    const rows = demoRows(50)
    const errors: string[] = []
    const onError = (event: ErrorEvent) => errors.push(event.message)
    window.addEventListener('error', onError)
    try {
      await render(
        <template>
          <LatticeGrid
            @data={{rows}}
            @getRowId={{demoRowId}}
            @label="Orders"
            @rowHeight={{32}}
            as |g|
          >
            <DemoColumns @g={{g}} @count={{3}} />
          </LatticeGrid>
        </template>,
      )
      assert.dom(header('c0')).hasAria('sort', 'none')
      // The engine sorts a number column descending first.
      await click(header('c0'))
      assert.dom(header('c0')).hasAria('sort', 'descending')
      assert.strictEqual(firstRowText(), '49', 'the rows render in the new order')
      await click(header('c0'))
      assert.dom(header('c0')).hasAria('sort', 'ascending')
      assert.strictEqual(firstRowText(), '0')
    } finally {
      window.removeEventListener('error', onError)
    }
    assert.false(
      errors.some(message => message.includes('You attempted to update')),
      'no backtracking error',
    )
    await a11yAuditChecked()
  })

  test('Shift+click adds a column to the sort', async function (assert) {
    const rows = demoRows(20)
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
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
    await click(header('c1'))
    await click(header('c2'), { shiftKey: true })
    assert.deepEqual(
      table.atoms.sorting.get().map(s => s.id),
      ['c1', 'c2'],
    )
    assert.dom(header('c1')).hasAria('sort', 'ascending')
    assert.dom(header('c2')).hasAria('sort', 'ascending')
    await click(header('c0'))
    assert.deepEqual(
      table.atoms.sorting.get().map(s => s.id),
      ['c0'],
      'a click with no Shift sorts by one column',
    )
    await a11yAuditChecked()
  })

  test('Enter on a header toggles the sort', async function (assert) {
    const rows = demoRows(20)
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    await focus(header('c0'))
    await triggerKeyEvent(header('c0'), 'keydown', 'Enter')
    assert.dom(header('c0')).hasAria('sort', 'descending', 'a number column sorts descending first')
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    assert.dom(header('c0')).hasAttribute('tabindex', '0', 'the header is the active cell')
    await a11yAuditChecked()
  })
})
