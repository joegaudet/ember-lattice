// LatticeChart: a chart of the rows of a table, through @ember-joinery/chart. The template
// declares the chart: `<c.Category>` puts the month on the x axis, and each `<c.Series>` gives one
// series with its label and its color. The Type control picks line, area or bar.
import Component from '@glimmer/component'
import { LatticeChart } from '@ember-lattice/charts'
import type { LatticeChartType } from '@ember-lattice/charts'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { makeSalesTable } from 'test-app/charts/fixtures'
import { expect } from '../editing/helpers.ts'
import Surface from '../surface.gts'

interface ChartArgs {
  label: string
  type: LatticeChartType
  salesLabel: string
  costColor: string
}

class ChartDemo extends Component<{ Args: ChartArgs }> {
  table = makeSalesTable()

  <template>
    <Surface @caption="Sales and cost by month, one series for each c.Series.">
      <LatticeChart @table={{this.table}} @type={{@type}} @label={{@label}} as |c|>
        <c.Category @column="month" />
        <c.Series @column="sales" @label={{@salesLabel}} />
        <c.Series @column="cost" @label="Cost" @color={{@costColor}} />
      </LatticeChart>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Charts/Chart',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales by month' },
    type: {
      type: 'select',
      label: 'Type',
      defaultValue: 'line',
      options: ['line', 'area', 'bar'],
    },
    salesLabel: { type: 'string', label: 'Sales series label', defaultValue: 'Sales' },
    costColor: {
      type: 'select',
      label: 'Cost series color',
      defaultValue: 'var(--chart-2)',
      options: ['var(--chart-1)', 'var(--chart-2)', 'var(--chart-3)', 'var(--chart-4)'],
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a line for each series, and the months on the x axis', async () => {
      await until(() => element.querySelector('figure.lt-chart') !== null, 'the chart')
      expect(
        query(element, 'figure.lt-chart figcaption').textContent?.trim(),
        'Sales by month',
        'the caption',
      )
      const ticks = [...element.querySelectorAll('[data-test-jn-part="xAxis-labels"] text')]
      expect(
        ticks.map(t => t.textContent?.trim()),
        ['Jan', 'Feb', 'Mar', 'Apr'],
        'the x axis',
      )
      expect(element.querySelectorAll('.recharts-line').length, 2, 'the lines')
      const names = [...element.querySelectorAll('table.lt-chart-data thead th')].map(th =>
        th.textContent?.trim(),
      )
      expect(names, ['Month', 'Sales', 'Cost'], 'the series names')
    })
  },
}

export const template = <template>
  <ChartDemo
    @label={{story.props.label}}
    @type={{story.props.type}}
    @salesLabel={{story.props.salesLabel}}
    @costColor={{story.props.costColor}}
  />
</template>
