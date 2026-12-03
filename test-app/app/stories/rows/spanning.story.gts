// LatticeGrid: merged cells. The Region column spans the rows with the same region, and the City
// cell of row s3 spans two columns. A covered cell is not in the grid.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { makeSalesTable } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, text } from './dom.ts'

class MergedSales extends Component<{ Args: { label: string } }> {
  table = makeSalesTable({
    columns: [
      { id: 'region', accessorKey: 'region', header: 'Region', size: 120, spanRows: true },
      {
        id: 'city',
        accessorKey: 'city',
        header: 'City',
        size: 120,
        spanColumns: ({ row: r }) => (r.id === 's3' ? 2 : 1),
      },
      { id: 'amount', accessorKey: 'amount', header: 'Amount', size: 100 },
    ],
  })
  <template><LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} /></template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Spanning',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const has = (selector: string) => element.querySelector(selector) !== null
    await step('East spans three rows', async () => {
      await until(() => has(cell(2, 1)), 'the first cell')
      const east = query(element, cell(2, 1))
      expect(east.getAttribute('aria-rowspan') === '3', 'East has aria-rowspan 3')
      expect(text(element, cell(2, 1)) === 'East', 'the merged cell shows East')
      expect(east.offsetHeight === 96, `the merged cell is three rows high (${east.offsetHeight})`)
      expect(!has(cell(3, 1)) && !has(cell(4, 1)), 'the covered cells are not in the grid')
      expect(text(element, cell(3, 2)) === 'Boston', 'the next cell keeps its column')
    })
    await step('Albany spans two columns', async () => {
      const albany = query(element, cell(4, 2))
      expect(albany.getAttribute('aria-colspan') === '2', 'Albany has aria-colspan 2')
      expect(albany.offsetWidth === 220, `the cell is two columns wide (${albany.offsetWidth})`)
      expect(!has(cell(4, 3)), 'the covered Amount cell is not in the grid')
      expect(query(element, cell(5, 1)).getAttribute('aria-rowspan') === '3', 'West spans 3')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Spanning"
    @caption="Cells merge across rows (Region) and across columns (the City of row s3)."
  >
    <MergedSales @label={{story.props.label}} />
  </Surface>
</template>
