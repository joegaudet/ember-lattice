import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { findAll, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import ChartsChart from 'docs-app/examples/charts-chart'

module('Example | charts-chart', function (hooks) {
  setupRenderingTest(hooks)

  test('a bar chart of the rows, with a caption and the customers on the x-axis', async function (assert) {
    await render(<template><ChartsChart /></template>)
    assert.dom('figure.lt-chart figcaption').hasText('Total by order')
    const ticks = findAll('[data-test-jn-part="xAxis-labels"] text').map(t => t.textContent?.trim())
    assert.deepEqual(ticks.slice(0, 2), ['Ada Lovelace', 'Grace Hopper'])
    assert.dom('.recharts-surface title').hasText('Total by order')
    await a11yAudit()
  })
})
