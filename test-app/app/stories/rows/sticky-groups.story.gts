// LatticeGrid: sticky group rows. Five open groups of 20 rows. While the rows of a group scroll,
// its group row stays under the header.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { manySales, rowFeatures, saleId } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { expect, row, scrollTo, text } from './dom.ts'

const sales = manySales(5, 20)
const openGroups = { grouping: ['region'], expanded: true }

const OpenGroups: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid
    @data={{sales}}
    @getRowId={{saleId}}
    @features={{rowFeatures}}
    @initialState={{openGroups}}
    @label={{@label}}
    @rowHeight={{32}}
    as |g|
  >
    <g.Column @id="region" @label="Region" @size={{120}} />
    <g.Column @id="city" @label="City" @size={{120}} />
    <g.Column @id="amount" @label="Amount" @size={{100}} @aggregate="sum" />
  </LatticeGrid>
</template>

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
