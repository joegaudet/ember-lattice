// Right-to-left: with `dir="rtl"` the grid mirrors. The pinned start column is on the right, and
// ArrowRight moves the active cell back toward the inline start.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { press, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows, valueIn } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { activePosition, bodyCell, expectTrue, headerCell } from './helpers.ts'

const rows = demoRows(20)
const columns = demoColumns(8, 1)

export const story = {
  name: 'Lattice/Grid/RTL',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the pinned start column is at the right edge', async () => {
      const scroller = query(element, '.lt-scroller').getBoundingClientRect()
      const first = headerCell(element, 'c0').getBoundingClientRect()
      const second = headerCell(element, 'c1').getBoundingClientRect()
      expectTrue(Math.abs(first.right - scroller.right) < 1, 'Column 0 is at the right edge')
      expectTrue(second.right <= first.left + 1, 'Column 1 is to the left of Column 0')
    })
    await step('ArrowLeft moves to the inline end, ArrowRight moves back', async () => {
      bodyCell(element, 2, 1).focus()
      await press('ArrowLeft')
      await until(() => activePosition() === '2:2', 'ArrowLeft goes to Column 1')
      await press('ArrowRight')
      await until(() => activePosition() === '2:1', 'ArrowRight goes back to Column 0')
    })
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="The grid in a right-to-left layout. Column 0 is pinned to the start."
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      dir="rtl"
      as |g|
    >
      <g.Column @id="c0" @label="Column 0" @value={{valueIn 0}} @pinned="start" />
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
