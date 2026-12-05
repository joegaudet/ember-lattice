import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { ChartHarness } from '@ember-lattice/test-support'
import ChartsChart from 'docs-app/examples/charts-chart'

module('Example | charts-chart', function (hooks) {
  setupRenderingTest(hooks)

  test('a bar chart from the declarations: the customers on the x-axis, one series', async function (assert) {
    await render(<template><ChartsChart /></template>)
    // `named` finds the chart by its name: the `@label` of the chart.
    const chart = ChartHarness.named(ember(), 'Total by order')
    await assert.harness(chart).isPresent()
    assert.strictEqual(await chart.caption(), 'Total by order')
    assert.strictEqual(await chart.title(), 'Total by order')
    // `<c.Category>` gives the x-axis labels.
    assert.deepEqual((await chart.xTicks()).slice(0, 2), ['Ada Lovelace', 'Grace Hopper'])
    // `<c.Series>` gives one series, with its `@label`.
    assert.strictEqual(await chart.seriesCount('bar'), 1)
    assert.deepEqual(await chart.series(), ['Order total'])
    assert.strictEqual(
      await chart.description(),
      'Bar chart of Order total by Customer, 6 points.',
      'the description names the series',
    )
    assert.strictEqual((await chart.seriesColors()).length, 1, 'the bars have the series color')
    await a11yAuditChecked()
  })
})
