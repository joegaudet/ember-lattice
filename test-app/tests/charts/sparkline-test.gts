// Sparkline cells: SVG full cells for LatticeGrid, one for each chart type.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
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
import { SparklineHarness } from '@ember-lattice/test-support'
import SalesColumns from 'test-app/charts/sales-columns'
import { SALES, features, salesId } from 'test-app/charts/fixtures'

const trend = (rowIndex: number) => SparklineHarness.inCell(ember(), 'Sales', rowIndex, 'trend')

module('Charts | sparkline cells', function (hooks) {
  setupRenderingTest(hooks)

  test('a line sparkline is an accessible SVG image in each row', async function (assert) {
    assert.strictEqual(sparklineLabel([0.123456, 2]), 'Trend: minimum 0.12, maximum 2, last 2')
    assert.strictEqual(sparklineLabel('x'), 'Trend: no data', 'a value that is not an array')
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SalesColumns @g={{g}} @trendCell={{LineSparkline}} />
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(await SparklineHarness.all(ember()).count(), 4, 'one sparkline in each row')
    assert.strictEqual(await trend(0).role(), 'img')
    assert.strictEqual(await trend(0).label(), 'Trend: minimum 1, maximum 9, last 5')
    assert.strictEqual((await trend(0).shape()).lines, 1)
    assert.strictEqual(await trend(2).label(), 'Trend: no data')
    assert.strictEqual((await trend(2).shape()).paths, 0, 'no path without data')
    assert.strictEqual((await trend(3).shape()).dots, 1, 'one value shows as a dot')
    await a11yAuditChecked()
  })

  test('an area sparkline fills under the line', async function (assert) {
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SalesColumns @g={{g}} @trendCell={{AreaSparkline}} />
        </LatticeGrid>
      </template>,
    )
    const shape = await trend(0).shape()
    assert.strictEqual(shape.areas, 1)
    assert.strictEqual(shape.lines, 1)
    await a11yAuditChecked()
  })

  test('column and bar sparklines draw one rect for each value, from the zero line', async function (assert) {
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SalesColumns @g={{g}} @trendCell={{ColumnSparkline}} />
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual((await trend(0).shape()).rects.length, 5)
    const negative = (await trend(1).shape()).rects
    assert.strictEqual(negative.length, 3)
    assert.true(negative[0]! >= negative[1]!, 'a negative column hangs below the zero line')
    assert.strictEqual(await trend(0).label(), 'Trend: minimum 1, maximum 9, last 5')
    await a11yAuditChecked()

    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Sales"
          @rowHeight={{32}}
          as |g|
        >
          <SalesColumns @g={{g}} @trendCell={{BarSparkline}} />
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual((await trend(0).shape()).rects.length, 5)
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
    assert.strictEqual(await SparklineHarness.all(ember()).count(), 1000)
    assert.true(ms < 2000, `1,000 cells in ${ms} ms`)
    await a11yAuditChecked()
  })
})
