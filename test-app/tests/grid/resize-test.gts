// LatticeGrid: column resize by a pointer drag on the separator, and by the keyboard.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, focus, render, triggerEvent, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import GridStyles from 'test-app/grid/grid-styles'
import { makeTable } from 'test-app/grid/fixtures'

const HANDLE = '.lt-header-cell[data-column-id="c1"] .lt-resize-handle'
const HEADER = '.lt-header-cell[data-column-id="c1"]'

module('Grid | column resize', function (hooks) {
  setupRenderingTest(hooks)

  for (const dir of ['ltr', 'rtl'] as const) {
    test(`[${dir}] a pointer drag on the separator resizes the column`, async function (assert) {
      const table = makeTable({ rowCount: 10, colCount: 3 })
      await render(
        <template>
          <GridStyles />
          <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} dir={{dir}} />
        </template>,
      )
      assert
        .dom(HANDLE)
        .hasAttribute('role', 'separator')
        .hasAria('orientation', 'vertical')
        .hasAria('valuenow', '100')
        .hasAria('label', 'Resize Column 1')
      // The test container is scaled: a CSS px is this many pointer px.
      const ratio = find(HEADER)!.getBoundingClientRect().width / 100
      const outward = dir === 'ltr' ? 1 : -1
      const x = find(HANDLE)!.getBoundingClientRect().left
      await triggerEvent(HANDLE, 'pointerdown', { pointerId: 1, button: 0, clientX: x })
      await triggerEvent(document, 'pointermove', {
        pointerId: 1,
        clientX: x + outward * 30 * ratio,
      })
      await triggerEvent(document, 'pointerup', { pointerId: 1, clientX: x + outward * 30 * ratio })
      assert.strictEqual(table.atoms.columnSizing.get()['c1'], 130, 'the column is 30 px wider')
      assert.dom(HEADER).hasStyle({ width: '130px' })
      assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="c1"]').hasStyle({ width: '130px' })
      assert.dom(HANDLE).hasAria('valuenow', '130')
      assert.deepEqual(table.atoms.sorting.get(), [], 'the drag does not sort')
      await a11yAudit()
    })
  }

  test('ArrowRight and ArrowLeft on the separator resize by 10 px', async function (assert) {
    const table = makeTable({ rowCount: 10, colCount: 3 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} />
      </template>,
    )
    await focus(HANDLE)
    await triggerKeyEvent(HANDLE, 'keydown', 'ArrowRight')
    await triggerKeyEvent(HANDLE, 'keydown', 'ArrowRight')
    assert.dom(HANDLE).hasAria('valuenow', '120')
    await triggerKeyEvent(HANDLE, 'keydown', 'ArrowLeft')
    assert.dom(HANDLE).hasAria('valuenow', '110')
    assert.dom(HEADER).hasStyle({ width: '110px' })
    assert.strictEqual(document.activeElement, find(HANDLE), 'the separator keeps the focus')
    await click(HANDLE)
    assert.deepEqual(table.atoms.sorting.get(), [], 'a click on the separator does not sort')
    await a11yAudit()
  })
})
