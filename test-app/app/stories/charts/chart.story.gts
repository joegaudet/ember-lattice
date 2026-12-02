// LatticeChart: a chart of the rows of a table, through @ember-joinery/chart. Each column is one
// series, and the first column is on the x axis. The Type control picks line, area or bar.
import Component from '@glimmer/component'
import { LatticeChart } from '@ember-lattice/charts'
import type { LatticeChartType } from '@ember-lattice/charts'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { makeSalesTable } from 'test-app/charts/fixtures'
import { expect } from '../editing/helpers.ts'
import Surface from '../surface.gts'

const COLUMNS = ['sales', 'cost']

class ChartDemo extends Component<{ Args: { label: string; type: LatticeChartType } }> {
  table = makeSalesTable()

  <template>
    <Surface @caption="Sales and cost by month, one series for each column.">
      <LatticeChart @table={{this.table}} @columns={{COLUMNS}} @type={{@type}} @label={{@label}} />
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
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a line for each column, and the months on the x axis', async () => {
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
    })
  },
}

export const template = <template>
  <ChartDemo @label={{story.props.label}} @type={{story.props.type}} />
</template>
