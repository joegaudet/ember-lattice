// GridHarness.tryCopy and GridHarness.liveMessage drive a real LatticeGrid: a copy that the grid
// writes gives its text, and a refused copy gives the reason (ADR 0028).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridHarness } from '@ember-lattice/test-support'
import { makeEditTable } from 'test-app/editing/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

module('Test support | GridHarness copy', function (hooks) {
  setupRenderingTest(hooks)

  test('tryCopy gives the text of a copy, and liveMessage is empty', async function (assert) {
    const { table } = makeEditTable(3)
    await render(
      <template><LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} /></template>,
    )
    const grid = GridHarness.named(ember(), 'Items')
    await grid.cell(1, 'name').focus()
    await grid.press('ArrowDown', { shiftKey: true })
    assert.deepEqual(await grid.tryCopy(), { text: 'Item 1\nItem 2' })
    assert.strictEqual(await grid.liveMessage(), '')
    await a11yAuditChecked()
  })

  test('tryCopy gives the reason of a refused copy, and liveMessage reads the announcement', async function (assert) {
    const { table } = makeEditTable(3)
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @copyLimit={{3}} />
      </template>,
    )
    const grid = GridHarness.named(ember(), 'Items')
    await grid.cell(0, 'name').focus()
    await grid.press('ArrowDown', { shiftKey: true })
    await grid.press('ArrowRight', { shiftKey: true })
    assert.deepEqual(await grid.tryCopy(), { refused: 'tooLarge' })
    assert.strictEqual(
      await grid.liveMessage(),
      'Copy refused: the selection has more than 3 cells.',
    )
    await a11yAuditChecked()
  })
})
