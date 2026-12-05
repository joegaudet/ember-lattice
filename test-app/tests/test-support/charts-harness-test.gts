// ChartHarness and SparklineHarness read a real LatticeChart and real sparkline cells.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { createQuery, role } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { LatticeGrid } from '@ember-lattice/ember'
import { ColumnSparkline, LatticeChart, LineSparkline } from '@ember-lattice/charts'
import { ChartHarness, SparklineHarness } from '@ember-lattice/test-support'
import SalesColumns from 'test-app/charts/sales-columns'
import { SALES, features, salesId } from 'test-app/charts/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import '../charts/solid.css'

install(QUnit)

module('Test support | ChartHarness', function (hooks) {
  setupRenderingTest(hooks)

  test('finds a chart by its caption; reads its title, ticks and series', async function (assert) {
    const columns = ['sales', 'cost']
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Monthly sales"
          @rowHeight={{32}}
        >
          <:columns as |g|><SalesColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <div class="solid">
              <LatticeChart @table={{grid.table}} @columns={{columns}} @type="bar" @label="Sales" />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const chart = ChartHarness.named(ember(), 'Sales')
    await assert.harness(chart).isPresent()
    await assert.harness(ChartHarness.named(ember(), 'Other')).isAbsent()
    assert.strictEqual(await chart.caption(), 'Sales')
    assert.strictEqual(await chart.title(), 'Sales')
    assert.strictEqual(await chart.description(), 'Bar chart of Sales and Cost by Month, 4 points.')
    assert.deepEqual(await chart.xTicks(), ['Jan', 'Feb', 'Mar', 'Apr'])
    assert.true((await chart.yTicks()).length > 1)
    assert.strictEqual(await chart.seriesCount('bar'), 2)
    assert.strictEqual(await chart.seriesCount('line'), 0)
    assert.strictEqual(await chart.barCount(), 8)
    await a11yAuditChecked()
  })

  test('reads the data table of the chart: series, categories and values', async function (assert) {
    const columns = ['sales', 'cost']
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Monthly sales"
          @rowHeight={{32}}
        >
          <:columns as |g|><SalesColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <div class="solid">
              <LatticeChart
                @table={{grid.table}}
                @columns={{columns}}
                @type="line"
                @label="Sales"
              />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(
      await createQuery(ember(), [], role('figure', { name: 'Sales' })).count(),
      1,
      'the figure gets its name from the caption',
    )
    const chart = ChartHarness.named(ember(), 'Sales')
    assert.deepEqual(await chart.series(), ['Sales', 'Cost'])
    assert.deepEqual(await chart.categories(), ['Jan', 'Feb', 'Mar', 'Apr'])
    assert.deepEqual(await chart.values(), [
      ['186', '80'],
      ['305', '200'],
      ['237', '120'],
      ['73', '190'],
    ])
    await a11yAuditChecked()
  })

  test('seriesColors reads the color of each series: a bar or area fill, a line stroke', async function (assert) {
    const columns = ['sales', 'cost']
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @label="Monthly sales"
          @rowHeight={{32}}
        >
          <:columns as |g|><SalesColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <div class="solid">
              <LatticeChart @table={{grid.table}} @columns={{columns}} @type="bar" @label="Bars" />
              <LatticeChart
                @table={{grid.table}}
                @columns={{columns}}
                @type="area"
                @label="Areas"
              />
              <LatticeChart @table={{grid.table}} @type="line" @label="Lines" as |c|>
                <c.Series @column="sales" @color="rgb(1, 2, 3)" />
                <c.Series @column="cost" @color="rgb(4, 5, 6)" />
              </LatticeChart>
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const probe = document.createElement('span')
    document.querySelector('#ember-testing')!.append(probe)
    const colorOf = (css: string) => {
      probe.style.color = css
      return getComputedStyle(probe).color
    }
    const tokens = [colorOf('var(--chart-1)'), colorOf('var(--chart-2)')]
    probe.remove()
    assert.deepEqual(await ChartHarness.named(ember(), 'Bars').seriesColors(), tokens)
    assert.deepEqual(await ChartHarness.named(ember(), 'Areas').seriesColors(), tokens)
    assert.deepEqual(await ChartHarness.named(ember(), 'Lines').seriesColors(), [
      'rgb(1, 2, 3)',
      'rgb(4, 5, 6)',
    ])
    await a11yAuditChecked()
  })
})

module('Test support | SparklineHarness', function (hooks) {
  setupRenderingTest(hooks)

  test('reads the sparkline of a cell: its name and its marks', async function (assert) {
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
    assert.strictEqual(await SparklineHarness.all(ember()).count(), 4)
    const first = SparklineHarness.inCell(ember(), 'Sales', 0, 'trend')
    assert.strictEqual(await first.role(), 'img')
    assert.strictEqual(await first.label(), 'Trend: minimum 1, maximum 9, last 5')
    assert.deepEqual(await first.shape(), { paths: 1, lines: 1, areas: 0, rects: [], dots: 0 })
    const one = SparklineHarness.inCell(ember(), 'Sales', 3, 'trend')
    assert.strictEqual((await one.shape()).dots, 1)
    assert.strictEqual(await SparklineHarness.all(ember()).at(2).label(), 'Trend: no data')
    await a11yAuditChecked()
  })

  test('reads the rects of a column sparkline', async function (assert) {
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
    const shape = await SparklineHarness.inCell(ember(), 'Sales', 0, 'trend').shape()
    assert.strictEqual(shape.rects.length, 5)
    await a11yAuditChecked()
  })
})
