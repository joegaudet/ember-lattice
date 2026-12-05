// LatticeChart in the template form (ADR 0028, FR-11): `<c.Category>` gives the column of the
// x-axis, and each `<c.Series>` gives one series with its label and its color. The declarations
// render no element, and the chart reads them after its block.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { tracked } from '@glimmer/tracking'
import { find, render, resetOnerror, settled, setupOnerror } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import './solid.css'
import { LatticeChart } from '@ember-lattice/charts'
import { ChartHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import SalesColumns from 'test-app/charts/sales-columns'
import { SALES, features, salesId } from 'test-app/charts/fixtures'

/** The computed value of a CSS color, as the browser gives the fill of a shape. */
function colorOf(css: string): string {
  const probe = document.createElement('span')
  probe.style.color = css
  document.querySelector('#ember-testing')!.append(probe)
  const color = getComputedStyle(probe).color
  probe.remove()
  return color
}

/** Collects the backtracking errors of the development build. */
function watchErrors() {
  const errors: string[] = []
  const onError = (event: ErrorEvent) => errors.push(event.message)
  window.addEventListener('error', onError)
  return { errors, stop: () => window.removeEventListener('error', onError) }
}

module('Charts | LatticeChart | template form', function (hooks) {
  setupRenderingTest(hooks)

  hooks.afterEach(() => resetOnerror())

  test('a series with @label and @color: one bar series, "Revenue", in --chart-3', async function (assert) {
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
              <LatticeChart @table={{grid.table}} @type="bar" @label="Revenue" as |c|>
                <c.Category @column="month" />
                <c.Series @column="sales" @label="Revenue" @color="var(--chart-3)" />
              </LatticeChart>
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(
      find('.solid')!.firstElementChild?.tagName,
      'FIGURE',
      'the declarations render no element',
    )
    const chart = ChartHarness.named(ember(), 'Revenue')
    assert.strictEqual(await chart.seriesCount('bar'), 1)
    assert.deepEqual(await chart.series(), ['Revenue'], 'the series name is @label')
    assert.strictEqual(await chart.description(), 'Bar chart of Revenue by Month, 4 points.')
    assert.deepEqual(await chart.xTicks(), ['Jan', 'Feb', 'Mar', 'Apr'])
    assert.notStrictEqual(colorOf('var(--chart-3)'), colorOf('var(--chart-1)'))
    assert.deepEqual(await chart.seriesColors(), [colorOf('var(--chart-3)')], 'the bars use @color')
    await a11yAuditChecked()
  })

  test('with no @label and no @color, a series is the same as in @columns', async function (assert) {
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
                @label="Engine"
              />
              <LatticeChart @table={{grid.table}} @type="line" @label="Declared" as |c|>
                <c.Series @column="sales" />
                <c.Series @column="cost" />
              </LatticeChart>
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const engine = ChartHarness.named(ember(), 'Engine')
    const declared = ChartHarness.named(ember(), 'Declared')
    assert.deepEqual(await declared.series(), ['Sales', 'Cost'], 'the column headers')
    assert.deepEqual(
      await declared.categories(),
      await engine.categories(),
      'the first other column',
    )
    assert.deepEqual(await declared.values(), await engine.values())
    assert.deepEqual(await declared.seriesColors(), await engine.seriesColors())
    assert.deepEqual(await declared.seriesColors(), [
      colorOf('var(--chart-1)'),
      colorOf('var(--chart-2)'),
    ])
    assert.strictEqual(await declared.seriesCount('line'), 2)
    await a11yAuditChecked()
  })

  test('<c.Category> sets the column of the x-axis', async function (assert) {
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
              <LatticeChart @table={{grid.table}} @type="area" @label="Cost by sales" as |c|>
                <c.Series @column="cost" />
                <c.Category @column="sales" />
              </LatticeChart>
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const chart = ChartHarness.named(ember(), 'Cost by sales')
    assert.deepEqual(await chart.categories(), ['186', '305', '237', '73'])
    assert.strictEqual(await chart.description(), 'Area chart of Cost by Sales, 4 points.')
    await a11yAuditChecked()
  })

  test('a series in an {{#if}} takes its template place, with no backtracking error', async function (assert) {
    class Model {
      @tracked showSales = false
    }
    const model = new Model()
    const watch = watchErrors()
    try {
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
                <LatticeChart @table={{grid.table}} @type="bar" @label="Sales" as |c|>
                  <c.Category @column="month" />
                  {{#if model.showSales}}
                    <c.Series @column="sales" @label="Sales" />
                  {{/if}}
                  <c.Series @column="cost" @label="Cost" />
                </LatticeChart>
              </div>
            </:toolbar>
          </LatticeGrid>
        </template>,
      )
      const chart = ChartHarness.named(ember(), 'Sales')
      assert.deepEqual(await chart.series(), ['Cost'])
      model.showSales = true
      await settled()
      assert.deepEqual(await chart.series(), ['Sales', 'Cost'], 'the template order')
      assert.strictEqual(await chart.seriesCount('bar'), 2)
      model.showSales = false
      await settled()
      assert.deepEqual(await chart.series(), ['Cost'], 'a removed declaration removes its series')
    } finally {
      watch.stop()
    }
    assert.deepEqual(watch.errors, [], 'no backtracking error')
    await a11yAuditChecked()
  })

  test('@columns and <c.Series> together fail', async function (assert) {
    assert.expect(1)
    const columns = ['sales']
    setupOnerror(error => {
      assert.true(String((error as Error).message).includes('give @columns or <c.Series>'))
    })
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
            <LatticeChart
              @table={{grid.table}}
              @columns={{columns}}
              @type="bar"
              @label="Sales"
              as |c|
            >
              <c.Series @column="cost" />
            </LatticeChart>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
  })

  test('@category and <c.Category> together fail', async function (assert) {
    assert.expect(1)
    setupOnerror(error => {
      assert.true(String((error as Error).message).includes('give @category or <c.Category>'))
    })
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
            <LatticeChart @table={{grid.table}} @category="month" @type="bar" @label="Sales" as |c|>
              <c.Category @column="month" />
              <c.Series @column="cost" />
            </LatticeChart>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
  })

  test('two series of one column fail with a clear message', async function (assert) {
    assert.expect(1)
    setupOnerror(error => {
      assert.true(String((error as Error).message).includes('two series have the column "cost"'))
    })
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
            <LatticeChart @table={{grid.table}} @type="bar" @label="Sales" as |c|>
              <c.Series @column="cost" />
              <c.Series @column="cost" @label="Again" />
            </LatticeChart>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
  })
})

module('Charts | LatticeChart | template form with @data', function (hooks) {
  setupRenderingTest(hooks)

  hooks.afterEach(() => resetOnerror())

  test('@data: the chart draws the rows, as a chart of a table with the same columns', async function (assert) {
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
              <LatticeChart @table={{grid.table}} @type="bar" @label="Table" as |c|>
                <c.Category @column="month" />
                <c.Series @column="sales" />
                <c.Series @column="cost" />
              </LatticeChart>
              <LatticeChart @data={{SALES}} @type="bar" @label="Rows" as |c|>
                <c.Category @column="month" @label="Month" />
                <c.Series @column="sales" @label="Sales" />
                <c.Series @column="cost" @label="Cost" />
              </LatticeChart>
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const fromTable = ChartHarness.named(ember(), 'Table')
    const fromRows = ChartHarness.named(ember(), 'Rows')
    assert.deepEqual(await fromRows.series(), ['Sales', 'Cost'])
    assert.deepEqual(await fromRows.categories(), await fromTable.categories())
    assert.deepEqual(await fromRows.values(), await fromTable.values())
    assert.deepEqual(await fromRows.seriesColors(), await fromTable.seriesColors())
    assert.strictEqual(
      await fromRows.description(),
      'Bar chart of Sales and Cost by Month, 4 points.',
    )
    await a11yAuditChecked()
  })

  test('@data: with no <c.Category>, the category is the first other key of a row', async function (assert) {
    await render(
      <template>
        <div class="solid">
          <LatticeChart @data={{SALES}} @type="line" @label="Sales" as |c|>
            <c.Series @column="sales" @label="Sales" />
          </LatticeChart>
        </div>
      </template>,
    )
    const chart = ChartHarness.named(ember(), 'Sales')
    assert.deepEqual(await chart.categories(), ['Jan', 'Feb', 'Mar', 'Apr'])
    assert.strictEqual(await chart.description(), 'Line chart of Sales by month, 4 points.')
    await a11yAuditChecked()
  })

  test('@data: a new array shows', async function (assert) {
    class Model {
      @tracked rows = SALES.slice(0, 2)
    }
    const model = new Model()
    await render(
      <template>
        <div class="solid">
          <LatticeChart @data={{model.rows}} @type="bar" @label="Sales" as |c|>
            <c.Category @column="month" @label="Month" />
            <c.Series @column="sales" @label="Sales" />
          </LatticeChart>
        </div>
      </template>,
    )
    const chart = ChartHarness.named(ember(), 'Sales')
    assert.deepEqual(await chart.categories(), ['Jan', 'Feb'])
    model.rows = SALES
    await settled()
    assert.deepEqual(await chart.categories(), ['Jan', 'Feb', 'Mar', 'Apr'])
    await a11yAuditChecked()
  })

  test('@table and @data together fail', async function (assert) {
    assert.expect(1)
    setupOnerror(error => {
      assert.true(String((error as Error).message).includes('give @table or @data, not both'))
    })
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
            <LatticeChart @table={{grid.table}} @data={{SALES}} @type="bar" @label="Sales" as |c|>
              <c.Series @column="cost" />
            </LatticeChart>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
  })

  test('no @table and no @data fails', async function (assert) {
    assert.expect(1)
    setupOnerror(error => {
      assert.true(String((error as Error).message).includes('give @table or @data'))
    })
    await render(
      <template>
        <LatticeChart @type="bar" @label="Sales" as |c|>
          <c.Series @column="cost" />
        </LatticeChart>
      </template>,
    )
  })
})
