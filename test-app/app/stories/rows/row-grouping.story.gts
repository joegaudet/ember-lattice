// LatticeGrid: client row groups. The sales rows are in groups by region. A group row shows a
// toggle, a label with the count and the sum of the amounts. A click on the toggle opens it.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { SALES, rowFeatures, saleId } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, row, text } from './dom.ts'

const byRegion = { grouping: ['region'] }

const SalesByRegion: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid
    @data={{SALES}}
    @getRowId={{saleId}}
    @features={{rowFeatures}}
    @initialState={{byRegion}}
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
  name: 'Lattice/Grid/Rows/Row grouping',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const grid = query(element, '.lt-grid')
    await step('the group rows show a level, a label and the sum', async () => {
      await until(() => grid.getAttribute('aria-rowcount') === '3', 'two group rows')
      const east = query(element, row(2))
      expect(east.getAttribute('aria-level') === '1', 'the group row is at level 1')
      expect(east.getAttribute('aria-expanded') === 'false', 'the group row is closed')
      expect(text(element, `${cell(2, 1)} .lt-group-label`) === 'East (3)', 'the East label')
      expect(text(element, cell(2, 3)) === '60', 'the East sum is 60')
      expect(text(element, cell(3, 3)) === '150', 'the West sum is 150')
    })
    await step('a click on the toggle opens the East group', async () => {
      await click(query(element, `${cell(2, 1)} .lt-group-toggle`))
      await until(() => grid.getAttribute('aria-rowcount') === '6', 'three more rows')
      expect(query(element, row(2)).getAttribute('aria-expanded') === 'true', 'East is open')
      expect(query(element, row(3)).getAttribute('aria-level') === '2', 'a child at level 2')
      expect(text(element, cell(3, 2)) === 'Boston', 'the first East row is in Boston')
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Row grouping"
    @caption="The rows are in groups by region. Each group row shows the count and the sum."
  >
    <SalesByRegion @label={{story.props.label}} />
  </Surface>
</template>
