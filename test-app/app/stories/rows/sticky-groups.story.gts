// LatticeGrid: sticky group rows. Five open groups of 20 rows. While the rows of a group scroll,
// its group row stays under the header.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { makeSalesTable, manySales } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { expect, row, scrollTo, text } from './dom.ts'

class OpenGroups extends Component<{ Args: { label: string } }> {
  table = makeSalesTable({
    data: manySales(5, 20),
    initialState: { grouping: ['region'], expanded: true },
  })
  <template><LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} /></template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Sticky groups',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const scroller = query(element, '.lt-scroller')
    // The page can have a scale: compare in CSS px.
    const scale = () => scroller.getBoundingClientRect().height / scroller.offsetHeight
    const offset = () =>
      (query(element, row(23)).getBoundingClientRect().top - scroller.getBoundingClientRect().top) /
        scale() -
      32
    await step('the Region 1 group row stays under the header', async () => {
      // Region 1 is row index 21. A scroll to row 25 puts its rows under the header.
      await scrollTo(scroller, 25 * 32)
      await until(
        () => element.querySelector(`${row(23)}[data-sticky]`) !== null,
        'a sticky group row',
      )
      expect(text(element, `${row(23)} .lt-group-label`) === 'Region 1 (20)', 'the label')
      await until(() => Math.abs(offset()) < 1, 'the group row under the header')
    })
    await step('above the view top, the group row goes back to its place', async () => {
      await scrollTo(scroller, 10 * 32)
      await until(() => Math.abs(offset() - 11 * 32) < 1, 'the group row in its place')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Sticky groups"
    @caption="Scroll the rows. The group row of the rows at the top stays under the header."
  >
    <OpenGroups @label={{story.props.label}} />
  </Surface>
</template>
