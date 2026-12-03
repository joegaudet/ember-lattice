import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'
import RowsGrouping from 'docs-app/examples/rows-grouping'

module('Example | rows-grouping', function (hooks) {
  setupRenderingTest(hooks)

  test('a treegrid of regions, with sums, and groups that expand', async function (assert) {
    await render(<template><RowsGrouping /></template>)
    // A grid with groups is a treegrid.
    const grid = GridHarness.named(ember(), 'Orders by region', [], 'treegrid')
    // The grouped column moves to the start, so its cell holds the group label. The groups are
    // in A to Z order: East, North, South, West.
    const north = grid.cell(1, 'region')
    // The row model loads the group rows from the source, after the first render.
    await north.self.waitFor('visible', { timeout: 5000 })
    await until(async () => (await north.text()) !== '', { message: 'the group label' })
    await assert.harness(north).readsAs('North (12)')
    assert.strictEqual(await north.level(), 1)
    assert.false(await north.isExpanded())

    await north.toggleGroup()
    const firstOrder = grid.cell(2, 'region')
    await firstOrder.self.waitFor('visible', { timeout: 5000 })
    assert.true(await north.isExpanded())
    assert.strictEqual(await firstOrder.level(), 2)
    await a11yAuditChecked()
  })
})
