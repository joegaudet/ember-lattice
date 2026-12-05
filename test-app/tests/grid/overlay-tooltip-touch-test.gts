// LatticeGrid: the "no rows" and loading overlays, cell tooltips, and touch input (ADR 0018).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  find,
  findAll,
  focus,
  render,
  rerender,
  scrollTo,
  tap,
  triggerEvent,
  triggerKeyEvent,
  waitUntil,
} from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridContextTarget } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'

const row = (ariaRow: number) => `.lt-body .lt-row[aria-rowindex="${ariaRow}"]`
const cell = (ariaRow: number, col: number) => `${row(ariaRow)} > [aria-colindex="${col}"]`

class Flags {
  @tracked loading = true
}

module('Grid | overlays', function (hooks) {
  setupRenderingTest(hooks)

  test('a grid with no rows shows "No rows" in a status outside the grid', async function (assert) {
    const data = demoRows(0)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert
      .dom('.lt-grid-root > .lt-overlay-message')
      .hasAttribute('role', 'status')
      .hasText('No rows')
    assert.dom('[role="grid"] .lt-overlay-message').doesNotExist()
    await a11yAuditChecked()
  })

  test('@loading shows the loading overlay; rows and no load show none', async function (assert) {
    const data = demoRows(5)
    const flags = new Flags()
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          @loading={{flags.loading}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-overlay-message').hasText('Loading…')
    assert.dom('.lt-grid').hasAria('busy', 'true')
    flags.loading = false
    await rerender()
    assert.dom('.lt-overlay-message').doesNotExist()
    assert.dom('.lt-grid').doesNotHaveAria('busy')
    await a11yAuditChecked()
  })
})

module('Grid | tooltips', function (hooks) {
  setupRenderingTest(hooks)

  test('a column tooltip shows on hover and on focus, with aria-describedby', async function (assert) {
    const tooltip = (value: unknown) => `Value ${String(value)}`
    const data = demoRows(5)
    const columnArgs = { 1: { tooltip } }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} @args={{columnArgs}} />
        </LatticeGrid>
      </template>,
    )
    await triggerEvent(cell(2, 2), 'mouseover')
    assert.dom('.lt-tooltip').hasAttribute('role', 'tooltip').hasText('Value 0:1')
    const id = find('.lt-tooltip')!.id
    assert.dom(cell(2, 2)).hasAria('describedby', id)
    assert.dom('[role="grid"] .lt-tooltip').doesNotExist('the tooltip is outside the grid')
    await triggerEvent(cell(2, 2), 'mouseout')
    assert.dom('.lt-tooltip').doesNotExist()
    assert.dom(cell(2, 2)).doesNotHaveAria('describedby')

    await focus(cell(3, 2))
    assert.dom('.lt-tooltip').hasText('Value 1:1')
    assert.dom(cell(3, 2)).hasAria('describedby', find('.lt-tooltip')!.id)
    await a11yAuditChecked()
    await triggerKeyEvent(cell(3, 2), 'keydown', 'Escape')
    assert.dom('.lt-tooltip').doesNotExist('Escape hides it')
    await focus(cell(3, 1))
    assert.dom('.lt-tooltip').doesNotExist('a column with no tooltip shows none')
    await a11yAuditChecked()
  })
})

module('Grid | touch', function (hooks) {
  setupRenderingTest(hooks)

  const touch = (selector: string, type: string, x = 10, y = 10) =>
    triggerEvent(selector, type, {
      pointerType: 'touch',
      pointerId: 7,
      isPrimary: true,
      button: 0,
      clientX: x,
      clientY: y,
    })

  test('a touch scroll moves the rows, and a tap focuses a cell', async function (assert) {
    const data = demoRows(1000)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    const scroller = find('.lt-scroller') as HTMLElement
    await touch('.lt-scroller', 'pointerdown')
    await scrollTo(scroller, 0, 400 * 32)
    await touch('.lt-scroller', 'pointerup')
    assert.dom(row(402)).exists('the rows in view render')
    await tap(cell(403, 2))
    assert.dom(cell(403, 2)).isFocused().hasAttribute('tabindex', '0')
    assert.strictEqual(findAll('[tabindex="0"]').length, 1, 'one tab stop')
    await a11yAuditChecked()
  })

  test('a long press opens the context menu of the cell', async function (assert) {
    const data = demoRows(10)
    const seen: GridContextTarget[] = []
    const onMenu = (target: GridContextTarget) => seen.push(target)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          @onCellContextMenu={{onMenu}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{3}} />
        </LatticeGrid>
      </template>,
    )
    await touch(cell(4, 2), 'pointerdown')
    await waitUntil(() => seen.length > 0, { timeout: 2000 })
    assert.strictEqual(seen[0]?.row.id, 'r2')
    assert.strictEqual(seen[0]?.column.id, 'c1')
    assert.false(seen[0]?.keyboard)
    await touch(cell(4, 2), 'pointerup')
    // The browser can send its own contextmenu event after a long press: it is ignored.
    await triggerEvent(cell(4, 2), 'contextmenu')
    assert.strictEqual(seen.length, 1, 'one request')

    // A press that moves is a scroll, not a long press.
    await touch(cell(5, 2), 'pointerdown')
    await touch(cell(5, 2), 'pointermove', 10, 60)
    await new Promise(resolve => setTimeout(resolve, 700))
    assert.strictEqual(seen.length, 1, 'no menu for a moved press')
    await touch(cell(5, 2), 'pointerup', 10, 60)
    await a11yAuditChecked()
  })
})
