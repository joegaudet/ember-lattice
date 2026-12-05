import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { ChartHarness } from '@ember-lattice/test-support'
import ChartsChartEngine from 'docs-app/examples/charts-chart-engine'

module('Example | charts-chart-engine', function (hooks) {
  setupRenderingTest(hooks)

  test('@columns gives one series for each column, named by its header', async function (assert) {
    await render(<template><ChartsChartEngine /></template>)
    const chart = ChartHarness.named(ember(), 'Total and items by order')
    await assert.harness(chart).isPresent()
    assert.strictEqual(await chart.seriesCount('line'), 2)
    // The column headers name the series.
    assert.deepEqual(await chart.series(), ['Total', 'Items'])
    // The first column that is not a series gives the x-axis labels.
    assert.deepEqual((await chart.categories()).slice(0, 2), ['Ada Lovelace', 'Grace Hopper'])
    await a11yAuditChecked()
  })
})
