// Sparkline cells: SVG full cells for LatticeGrid, one for each chart type.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { findAll, render } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import './solid.css'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  AreaSparkline,
  BarSparkline,
  ColumnSparkline,
  LineSparkline,
  sparklineLabel,
} from '@ember-lattice/charts'
import { makeSalesTable } from 'test-app/charts/fixtures'

const svgs = () => findAll('.lt-body svg.lt-sparkline') as SVGSVGElement[]
const svg = (index: number) => svgs()[index]!

module('Charts | sparkline cells', function (hooks) {
  setupRenderingTest(hooks)

  test('a line sparkline is an accessible SVG image in each row', async function (assert) {
    assert.strictEqual(sparklineLabel([0.123456, 2]), 'Trend: minimum 0.12, maximum 2, last 2')
    assert.strictEqual(sparklineLabel('x'), 'Trend: no data', 'a value that is not an array')
    const table = makeSalesTable(LineSparkline)
    await render(
      <template><LatticeGrid @table={{table}} @label="Sales" @rowHeight={{32}} /></template>,
    )
    assert.strictEqual(svgs().length, 4, 'one sparkline in each row')
    assert
      .dom(svg(0))
      .hasAttribute('role', 'img')
      .hasAria('label', 'Trend: minimum 1, maximum 9, last 5')
    assert.dom('path.lt-sparkline-line', svg(0)).exists()
    assert.dom(svg(2)).hasAria('label', 'Trend: no data')
    assert.dom('path', svg(2)).doesNotExist('no path without data')
    assert.dom('circle', svg(3)).exists({ count: 1 }, 'one value shows as a dot')
    await a11yAuditChecked()
  })

  test('an area sparkline fills under the line', async function (assert) {
    const table = makeSalesTable(AreaSparkline)
    await render(
      <template><LatticeGrid @table={{table}} @label="Sales" @rowHeight={{32}} /></template>,
    )
    assert.dom('path.lt-sparkline-area', svg(0)).exists()
    assert.dom('path.lt-sparkline-line', svg(0)).exists()
    await a11yAuditChecked()
  })

  test('column and bar sparklines draw one rect for each value, from the zero line', async function (assert) {
    const columns = makeSalesTable(ColumnSparkline)
    await render(
      <template><LatticeGrid @table={{columns}} @label="Sales" @rowHeight={{32}} /></template>,
    )
    assert.dom('rect', svg(0)).exists({ count: 5 })
    const negative = [...svg(1).querySelectorAll('rect')]
    assert.strictEqual(negative.length, 3)
    assert.true(
      Number(negative[0]!.getAttribute('y')) >= Number(negative[1]!.getAttribute('y')),
      'a negative column hangs below the zero line',
    )
    assert.dom(svg(0)).hasAria('label', 'Trend: minimum 1, maximum 9, last 5')
    await a11yAuditChecked()

    const bars = makeSalesTable(BarSparkline)
    await render(
      <template><LatticeGrid @table={{bars}} @label="Sales" @rowHeight={{32}} /></template>,
    )
    assert.dom('rect', svg(0)).exists({ count: 5 })
    await a11yAuditChecked()
  })

  test('1,000 sparkline cells render fast (a measure, logged)', async function (assert) {
    const values = Array.from({ length: 1000 }, (_, i) =>
      Array.from({ length: 20 }, (_, j) => Math.sin(i + j) * 10),
    )
    const start = performance.now()
    await render(
      <template>
        <div class="solid">
          <p>Sparklines</p>
          {{#each values as |value|}}
            <LineSparkline @value={{value}} />
          {{/each}}
        </div>
      </template>,
    )
    void document.body.offsetHeight
    const ms = Math.round(performance.now() - start)
    console.log(`Charts sparkline perf ${JSON.stringify({ cells: 1000, points: 20, ms })}`)
    assert.strictEqual(findAll('svg.lt-sparkline').length, 1000)
    assert.true(ms < 2000, `1,000 cells in ${ms} ms`)
    await a11yAuditChecked()
  })
})
