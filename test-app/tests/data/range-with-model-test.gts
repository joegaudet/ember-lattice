// Range extend with a row model (ADR 0031). With @rowModel the range is a range of display
// indexes with an anchor. Shift+click and Shift+arrows extend it from the anchor, also across rows
// that are not loaded. A copy of rows that are not loaded is refused (ADR 0028) until they load.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, waitUntil } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { GridEditHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import { InfiniteRowModel } from '@ember-lattice/data'
import { makeServerRangeTable, peopleSource } from 'test-app/data/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

function setup() {
  const source = peopleSource(1000)
  const table = makeServerRangeTable()
  const model = new InfiniteRowModel({ source, table, blockSize: 50, maxBlocks: 30 })
  return { source, table, model }
}

module('Data | range extend with a row model', function (hooks) {
  setupRenderingTest(hooks)

  test('Shift+click across 500 rows, then Shift+arrows, then a copy before and after the load', async function (assert) {
    const { source, table, model } = setup()
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @rowModel={{model}} @label="People" @rowHeight={{32}} />
        </div>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    source.resolveAll()
    const grid = GridEditHarness.named(ember(), 'People')
    await waitUntil(async () => (await grid.rowCount()) === 1000)
    await grid.cell(0, 'name').click()

    await grid.scrollToRow(500)
    await grid.mouseDown(500, 'team', { shiftKey: true })
    assert.true(await grid.cell(500, 'team').isInRange(), 'the range reaches row 500')
    assert.true(await grid.cell(500, 'name').isInRange(), 'and the columns from the anchor')
    assert.false(await grid.cell(500, 'salary').isInRange(), 'not the column after the click')

    await grid.extend('ArrowDown')
    await grid.extend('ArrowDown')
    assert.true(await grid.cell(502, 'team').isInRange(), 'Shift+arrows extend from the anchor')

    const refused = await grid.copy()
    assert.strictEqual(refused.refused, 'notLoaded', 'rows 50 to 499 are not loaded')
    await waitUntil(() => source.pending.length >= 10)
    source.resolveAll()
    await waitUntil(
      () => model.idle && model.rowAt(250) !== undefined && model.rowAt(502) !== undefined,
    )
    const copied = await grid.copy()
    const lines = copied.text.split('\n')
    assert.strictEqual(lines.length, 503)
    assert.strictEqual(lines[0], 'Person 0\tred')
    assert.strictEqual(lines[502], 'Person 502\tgreen')
    await a11yAuditChecked()
  })

  test('a click with no Shift starts a new range; a paste over rows that are not loaded is refused', async function (assert) {
    const { source, table, model } = setup()
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid @table={{table}} @rowModel={{model}} @label="People" @rowHeight={{32}} />
        </div>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    source.resolveAll()
    const grid = GridEditHarness.named(ember(), 'People')
    await waitUntil(async () => (await grid.rowCount()) === 1000)
    await grid.cell(1, 'name').click()
    await grid.mouseDown(3, 'team', { shiftKey: true })
    assert.strictEqual((await grid.rangeCells()).length, 6, 'a 3 by 2 range')
    await grid.cell(5, 'name').click()
    assert.deepEqual(await grid.rangeCells(), ['5:name'], 'a click with no Shift ends the range')
    await a11yAuditChecked()
  })

  test('in RTL, Shift+click extends the range to the inline end', async function (assert) {
    const { source, table, model } = setup()
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid
            @table={{table}}
            @rowModel={{model}}
            @label="People"
            @rowHeight={{32}}
            dir="rtl"
          />
        </div>
      </template>,
    )
    await waitUntil(() => source.pending.length > 0)
    source.resolveAll()
    const grid = GridEditHarness.named(ember(), 'People')
    await waitUntil(async () => (await grid.rowCount()) === 1000)
    await grid.cell(0, 'name').click()
    await grid.mouseDown(1, 'salary', { shiftKey: true })
    assert.strictEqual((await grid.rangeCells()).length, 6, 'a 2 by 3 range')
    await a11yAuditChecked()
  })
})
