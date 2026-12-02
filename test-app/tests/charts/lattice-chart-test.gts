// LatticeChart: a chart of the rows of a table, through @ember-joinery/chart.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { findAll, render, rerender } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import './solid.css'
import { LatticeChart } from '@ember-lattice/charts'
import { makeSalesTable } from 'test-app/charts/fixtures'

// The x-axis labels, as the Joinery chart harness reads them.
const xTicks = () =>
  findAll('[data-test-jn-part="xAxis-labels"] text').map(t => t.textContent?.trim())

module('Charts | LatticeChart', function (hooks) {
  setupRenderingTest(hooks)

  test('a line chart of the current rows: one line for each column, the first column on x', async function (assert) {
    const table = makeSalesTable()
    const columns = ['sales', 'cost']
    await render(
      <template>
        <div class="solid">
          <LatticeChart
            @table={{table}}
            @columns={{columns}}
            @type="line"
            @label="Sales by month"
          />
        </div>
      </template>,
    )
    assert.dom('figure.lt-chart figcaption').hasText('Sales by month')
    assert.deepEqual(xTicks(), ['Jan', 'Feb', 'Mar', 'Apr'])
    assert.dom('.recharts-line').exists({ count: 2 }, 'one line for each column')
    assert.dom('.recharts-surface title').hasText('Sales by month')
    await a11yAuditChecked()
  })

  test('the chart follows the row order of the table', async function (assert) {
    const table = makeSalesTable()
    const columns = ['sales']
    await render(
      <template>
        <div class="solid">
          <LatticeChart @table={{table}} @columns={{columns}} @type="bar" @label="Sales" />
        </div>
      </template>,
    )
    assert.dom('.recharts-bar-rectangle').exists({ count: 4 })
    table.setSorting([{ id: 'sales', desc: true }])
    await rerender()
    assert.deepEqual(xTicks(), ['Feb', 'Mar', 'Jan', 'Apr'])
    await a11yAuditChecked()
  })

  test('a selected range: the given row ids and column ids only, with a category column', async function (assert) {
    const table = makeSalesTable()
    const columns = ['cost']
    const rowIds = ['mar', 'jan']
    await render(
      <template>
        <div class="solid">
          <LatticeChart
            @table={{table}}
            @columns={{columns}}
            @rowIds={{rowIds}}
            @category="month"
            @type="area"
            @label="Cost"
          />
        </div>
      </template>,
    )
    assert.deepEqual(xTicks(), ['Jan', 'Mar'], 'in table order')
    assert.dom('.recharts-area').exists({ count: 1 })
    await a11yAuditChecked()
  })
})
