// Chart a range: select cells, open the cell context menu, and pick "Chart range". A chart of
// the selected rows and number columns shows under the grid.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import {
  cellSelectionFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridContextMenu } from '@ember-lattice/ui'
import { RangeChart } from '@ember-lattice/charts'
import type { LatticeChartType } from '@ember-lattice/charts'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { center, click, query, until } from '../play.ts'
import { SALES } from 'test-app/charts/fixtures'
import type { Sales } from 'test-app/charts/fixtures'
import { expect } from '../editing/helpers.ts'
import Surface from '../surface.gts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  cellSelectionFeature,
})

const columns: Array<ColumnDef<typeof features, Sales>> = [
  { id: 'month', header: 'Month', accessorKey: 'month' },
  { id: 'sales', header: 'Sales', accessorKey: 'sales' },
  { id: 'cost', header: 'Cost', accessorKey: 'cost' },
]

class RangeChartDemo extends Component<{ Args: { label: string; type: LatticeChartType } }> {
  table = constructTable({
    features,
    columns,
    data: SALES,
    getRowId: (row: Sales) => row.month.toLowerCase(),
    autoResetCellSelection: false,
  })
  @tracked open = false
  show = () => (this.open = true)

  <template>
    <Surface @caption="Select cells, right-click the range, and pick Chart range.">
      <div style="block-size: 200px">
        <LatticeGrid @table={{this.table}} @label="Sales" @rowHeight={{32}}>
          <:contextMenu as |menu|>
            <GridContextMenu @menu={{menu}}>
              <:export as |m|><m.Item @onSelect={{this.show}}>Chart range</m.Item></:export>
            </GridContextMenu>
          </:contextMenu>
        </LatticeGrid>
      </div>
      {{#if this.open}}
        <RangeChart @table={{this.table}} @type={{@type}} @label={{@label}} />
      {{/if}}
    </Surface>
  </template>
}

const menuItem = (label: string) =>
  [...document.querySelectorAll<HTMLElement>('[role^="menuitem"]')].find(
    el => el.textContent?.trim() === label,
  )

export const story = {
  name: 'Lattice/Charts/Range chart',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Chart of the range' },
    type: { type: 'select', label: 'Type', defaultValue: 'bar', options: ['bar', 'line', 'area'] },
  }),
  play: async ({ element, step }: PlayContext) => {
    const cellOf = (row: string, col: string) =>
      query(element, `.lt-body [data-row-id="${row}"] > [data-column-id="${col}"]`)
    await step('a Shift+click selects Jan to Mar, Month and Sales', async () => {
      await click(cellOf('jan', 'month'))
      await click(cellOf('mar', 'sales'), { shiftKey: true })
      await until(
        () => cellOf('feb', 'sales').getAttribute('aria-selected') === 'true',
        'the range is selected',
      )
    })
    await step('the context menu item opens a chart of the range', async () => {
      const target = cellOf('feb', 'sales')
      const at = center(target)
      target.dispatchEvent(
        new MouseEvent('contextmenu', {
          bubbles: true,
          cancelable: true,
          button: 2,
          clientX: at.x,
          clientY: at.y,
        }),
      )
      await until(() => menuItem('Chart range') !== undefined, 'the menu opens')
      await click(menuItem('Chart range')!)
      await until(
        () => element.querySelector('figure.lt-chart') !== null && !menuItem('Chart range'),
        'the chart shows and the menu closes',
      )
      expect(
        query(element, 'figure.lt-chart figcaption').textContent?.trim(),
        'Chart of the range',
        'the caption',
      )
      const ticks = [...element.querySelectorAll('[data-test-jn-part="xAxis-labels"] text')]
      expect(
        ticks.map(t => t.textContent?.trim()),
        ['Jan', 'Feb', 'Mar'],
        'the x axis',
      )
      expect(element.querySelectorAll('.recharts-bar-rectangle').length, 3, 'one bar a row')
    })
  },
}

export const template = <template>
  <RangeChartDemo @label={{story.props.label}} @type={{story.props.type}} />
</template>
