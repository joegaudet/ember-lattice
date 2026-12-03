import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { SparklineHarness } from '@ember-lattice/test-support'
import ChartsSparklines from 'docs-app/examples/charts-sparklines'

module('Example | charts-sparklines', function (hooks) {
  setupRenderingTest(hooks)

  test('each cell is an SVG image that names its minimum, maximum and last value', async function (assert) {
    await render(<template><ChartsSparklines /></template>)
    // `inCell` finds the sparkline in a cell: the grid name, the 0-based row and the column ID.
    const trend = SparklineHarness.inCell(ember(), 'Sales trends', 0, 'trend')
    assert.strictEqual(await trend.role(), 'img')
    assert.true(/^Trend: minimum \d+, maximum \d+, last \d+$/.test(await trend.label()))
    const days = SparklineHarness.inCell(ember(), 'Sales trends', 0, 'days')
    assert.strictEqual(await days.role(), 'img')
    await a11yAuditChecked()
  })
})
