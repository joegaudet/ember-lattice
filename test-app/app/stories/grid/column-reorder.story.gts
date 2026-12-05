// Column reorder: drag a header to a new place. The cells follow the header, and the drag does
// not sort, though each column can sort. Each render makes a new grid.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { center, drag, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, headerCell, headerIds, sortOf } from './helpers.ts'

const rows = demoRows(20)
const columns = demoColumns(4)

const same = (a: string[], b: string[]) => JSON.stringify(a) === JSON.stringify(b)

export const story = {
  name: 'Lattice/Grid/Columns/Reorder',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a drag of Column 0 onto Column 2 moves it there', async () => {
      await drag(headerCell(element, 'c0'), center(headerCell(element, 'c2')))
      await until(() => same(headerIds(element), ['c1', 'c2', 'c0', 'c3']), 'the new order')
      expectEqual(headerCell(element, 'c0').getAttribute('aria-colindex'), '3', 'aria-colindex')
      const cells = Array.from(
        element.querySelectorAll('.lt-body .lt-row[aria-rowindex="2"] .lt-cell'),
      ).map(c => c.getAttribute('data-column-id'))
      expectEqual(cells, ['c1', 'c2', 'c0', 'c3'], 'the cells follow')
      expectEqual(sortOf(element, 'c0'), 'none', 'the drag does not sort')
    })
    await step('a drag toward the start moves Column 3 to the first place', async () => {
      await drag(headerCell(element, 'c3'), center(headerCell(element, 'c1')))
      await until(() => same(headerIds(element), ['c3', 'c1', 'c2', 'c0']), 'the new order')
    })
  },
}

export const template = <template>
  <Surface @height="360px" @caption="Drag a header to move its column.">
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @sortable={{true}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
