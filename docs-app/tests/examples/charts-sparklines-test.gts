import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import ChartsSparklines from 'docs-app/examples/charts-sparklines'

module('Example | charts-sparklines', function (hooks) {
  setupRenderingTest(hooks)

  test('each cell is an SVG image that names its minimum, maximum and last value', async function (assert) {
    await render(<template><ChartsSparklines /></template>)
    const svg = '.lt-row[aria-rowindex="2"] [data-column-id="trend"] svg'
    assert.dom(svg).hasAttribute('role', 'img')
    assert.dom(svg).hasAria('label', /^Trend: minimum \d+, maximum \d+, last \d+$/)
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="days"] svg').hasAttribute('role', 'img')
    await a11yAudit()
  })
})
