// Sparkline cells: the Trend column draws a small SVG chart in each row. Each sparkline is an
// image with a label that says the minimum, the maximum and the last value. The Type control
// picks line, area, column or bar.
import Component from '@glimmer/component'
import { cached } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import { AreaSparkline, BarSparkline, ColumnSparkline, LineSparkline } from '@ember-lattice/charts'
import type { SparklineType } from '@ember-lattice/charts'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { until } from '../play.ts'
import { makeSalesTable } from 'test-app/charts/fixtures'
import { expect } from '../editing/helpers.ts'
import Surface from '../surface.gts'

const CELLS = {
  line: LineSparkline,
  area: AreaSparkline,
  column: ColumnSparkline,
  bar: BarSparkline,
}

class SparklineGrid extends Component<{ Args: { label: string; type: SparklineType } }> {
  @cached
  get table() {
    return makeSalesTable(CELLS[this.args.type])
  }

  <template>
    <Surface @caption="The Trend column shows a sparkline of each row.">
      <div style="block-size: 220px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
      </div>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Charts/Sparklines',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales' },
    type: {
      type: 'select',
      label: 'Type',
      defaultValue: 'line',
      options: ['line', 'area', 'column', 'bar'],
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    const svgs = () => [...element.querySelectorAll<SVGSVGElement>('.lt-body svg.lt-sparkline')]
    await step('each row has an accessible sparkline image', async () => {
      await until(() => svgs().length === 4, 'four sparklines')
      const first = svgs()[0]!
      expect(first.getAttribute('role'), 'img', 'the role')
      expect(first.getAttribute('aria-label'), 'Trend: minimum 1, maximum 9, last 5', 'the label')
      expect(first.querySelector('path.lt-sparkline-line') !== null, true, 'the line')
      expect(svgs()[2]!.getAttribute('aria-label'), 'Trend: no data', 'an empty trend')
    })
  },
}

export const template = <template>
  <SparklineGrid @label={{story.props.label}} @type={{story.props.type}} />
</template>
