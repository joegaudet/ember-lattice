// LatticeGrid: column reorder by a pointer drag of a header.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, render, triggerEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import GridStyles from 'test-app/grid/grid-styles'
import { makeTable } from 'test-app/grid/fixtures'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`
const headerIds = () => findAll('.lt-header-cell').map(h => h.getAttribute('data-column-id'))

async function drag(from: string, to: string) {
  const start = find(header(from))!.getBoundingClientRect()
  const end = find(header(to))!.getBoundingClientRect()
  const y = start.top + start.height / 2
  const x = start.left + 4
  const target = { clientX: end.left + end.width / 2, clientY: end.top + end.height / 2 }
  await triggerEvent(header(from), 'pointerdown', {
    pointerId: 1,
    button: 0,
    clientX: x,
    clientY: y,
  })
  await triggerEvent(document, 'pointermove', { pointerId: 1, ...target })
  await triggerEvent(document, 'pointerup', { pointerId: 1, ...target })
  // The browser sends a click after the press; it must not sort.
  await click(header(from))
}

module('Grid | column reorder', function (hooks) {
  setupRenderingTest(hooks)

  test('a header drag moves the column, and the drag does not sort', async function (assert) {
    const table = makeTable({ rowCount: 5, colCount: 4 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} />
      </template>,
    )
    await drag('c0', 'c2')
    assert.deepEqual(headerIds(), ['c1', 'c2', 'c0', 'c3'], 'the headers are in the new order')
    assert.dom(header('c0')).hasAria('colindex', '3')
    assert.deepEqual(
      [...find('.lt-row[aria-rowindex="2"]')!.querySelectorAll('.lt-cell')].map(c =>
        c.getAttribute('data-column-id'),
      ),
      ['c1', 'c2', 'c0', 'c3'],
      'the cells follow',
    )
    assert.deepEqual(table.atoms.sorting.get(), [], 'no sort')

    await drag('c3', 'c1')
    assert.deepEqual(headerIds(), ['c3', 'c1', 'c2', 'c0'], 'a drag toward the start')
    await a11yAudit()
  })

  test('a press with no move is a click: it sorts', async function (assert) {
    const table = makeTable({ rowCount: 5, colCount: 3 })
    await render(
      <template>
        <GridStyles />
        <LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} />
      </template>,
    )
    await triggerEvent(header('c1'), 'pointerdown', { pointerId: 1, button: 0, clientX: 10 })
    await triggerEvent(document, 'pointerup', { pointerId: 1, clientX: 11 })
    await click(header('c1'))
    assert.dom(header('c1')).hasAria('sort', 'ascending')
    assert.deepEqual(headerIds(), ['c0', 'c1', 'c2'])
    await a11yAudit()
  })
})
