// LatticeChart: a chart of the rows of a table, through @ember-joinery/chart.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, rerender } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import './solid.css'
import { LatticeChart } from '@ember-lattice/charts'
import { ChartHarness } from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import SalesColumns from 'test-app/charts/sales-columns'
import { SALES, features, salesId } from 'test-app/charts/fixtures'
import { salesTable } from 'test-app/grid/table-of'

module('Charts | LatticeChart', function (hooks) {
  setupRenderingTest(hooks)

  test('a line chart of the current rows: one line for each column, the first column on x', async function (assert) {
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
                @label="Sales by month"
              />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const chart = ChartHarness.named(ember(), 'Sales by month')
    assert.strictEqual(await chart.caption(), 'Sales by month')
    assert.deepEqual(await chart.xTicks(), ['Jan', 'Feb', 'Mar', 'Apr'])
    assert.strictEqual(await chart.seriesCount('line'), 2, 'one line for each column')
    assert.strictEqual(await chart.title(), 'Sales by month')
    await a11yAuditChecked()
  })

  test('the chart follows the row order of the table', async function (assert) {
    const host = LatticeGrid.stateHost()
    const columns = ['sales']
    await render(
      <template>
        <LatticeGrid
          @data={{SALES}}
          @getRowId={{salesId}}
          @features={{features}}
          @stateHost={{host}}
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
    const table = salesTable(host)
    const chart = ChartHarness.named(ember(), 'Sales')
    assert.strictEqual(await chart.barCount(), 4)
    table.setSorting([{ id: 'sales', desc: true }])
    await rerender()
    assert.deepEqual(await chart.xTicks(), ['Feb', 'Mar', 'Jan', 'Apr'])
    await a11yAuditChecked()
  })

  test('a selected range: the given row ids and column ids only, with a category column', async function (assert) {
    const columns = ['cost']
    const rowIds = ['mar', 'jan']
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
                @rowIds={{rowIds}}
                @category="month"
                @type="area"
                @label="Cost"
              />
            </div>
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const chart = ChartHarness.named(ember(), 'Cost')
    assert.deepEqual(await chart.xTicks(), ['Jan', 'Mar'], 'in table order')
    assert.strictEqual(await chart.seriesCount('area'), 1)
    await a11yAuditChecked()
  })
})
