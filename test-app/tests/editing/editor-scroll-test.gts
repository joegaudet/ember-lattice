// Editing: the editor follows its cell when the grid scrolls (ADR 0012, ADR 0002 amendment 1).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, focus, render, triggerKeyEvent, waitUntil } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from 'test-app/editing/fixtures'

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const editor = () => find('.lt-overlay .lt-editor') as HTMLElement

module('Editing | editor and scroll', function (hooks) {
  setupRenderingTest(hooks)

  test('the editor moves with its cell; out of the view it is clipped, and it keeps the focus', async function (assert) {
    const { table, onCellEdit } = makeEditTable(200)
    const editing = new EditController({ onCellEdit })
    await render(
      <template>
        <div style="block-size: 320px; display: grid">
          <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
        </div>
      </template>,
    )
    await focus(cell(3, 'name'))
    await triggerKeyEvent(cell(3, 'name'), 'keydown', 'Enter')
    const scroller = find('.lt-scroller') as HTMLElement
    scroller.scrollTop = 64
    scroller.dispatchEvent(new Event('scroll'))
    await waitUntil(
      () =>
        Math.abs(
          editor().getBoundingClientRect().top - cell(3, 'name').getBoundingClientRect().top,
        ) < 1,
      { timeout: 1000 },
    )
    assert.dom('.lt-overlay .lt-editor').doesNotHaveAttribute('data-lt-offscreen')
    scroller.scrollTop = 3000
    scroller.dispatchEvent(new Event('scroll'))
    await waitUntil(() => editor().hasAttribute('data-lt-offscreen'), { timeout: 1000 })
    assert.dom('.lt-overlay .lt-editor .fw-control').isFocused('the control keeps the focus')
    assert
      .dom('.lt-body .lt-row[data-row-id="i3"]')
      .hasAttribute('data-held', '', 'the row is held')
    scroller.scrollTop = 0
    scroller.dispatchEvent(new Event('scroll'))
    await waitUntil(() => !editor().hasAttribute('data-lt-offscreen'), { timeout: 1000 })
    assert.true(
      Math.abs(editor().getBoundingClientRect().top - cell(3, 'name').getBoundingClientRect().top) <
        1,
      'back on the cell',
    )
    await a11yAuditChecked()
  })
})
