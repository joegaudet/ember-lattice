// LatticeGrid: pinned rows. One row is pinned at the top and one at the bottom. They stay in
// view while the other rows scroll.
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { manySales, rowFeatures, saleId } from 'test-app/grid/row-fixtures'
import Surface from '../surface.gts'
import { cell, expect, row, scrollTo, text } from './dom.ts'

const sales = manySales(1, 50)
const pinned = { rowPinning: { top: ['s0-3'], bottom: ['s0-7'] } }

const PinnedRows: TOC<{ Args: { label: string } }> = <template>
  <LatticeGrid
    @data={{sales}}
    @getRowId={{saleId}}
    @features={{rowFeatures}}
    @initialState={{pinned}}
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
  name: 'Lattice/Grid/Rows/Row pinning',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Sales' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const scroller = query(element, '.lt-scroller')
    const scale = () => scroller.getBoundingClientRect().height / scroller.offsetHeight
    const box = (aria: number) => {
      const rect = query(element, row(aria)).getBoundingClientRect()
      const origin = scroller.getBoundingClientRect().top
      return { top: (rect.top - origin) / scale(), bottom: (rect.bottom - origin) / scale() }
    }
    await step('the top row comes first and the bottom row comes last', async () => {
      await until(() => element.querySelector(row(51)) !== null, 'the bottom row')
      expect(query(element, row(2)).dataset['rowPinned'] === 'top', 'row 2 is pinned at the top')
      expect(text(element, cell(2, 2)) === 'City 3', 'the top row is City 3')
      expect(query(element, row(51)).dataset['rowPinned'] === 'bottom', 'the last row is pinned')
      expect(text(element, cell(51, 2)) === 'City 7', 'the bottom row is City 7')
    })
    await step('after a scroll, the pinned rows stay in view', async () => {
      await scrollTo(scroller, 20 * 32)
      await until(() => Math.abs(box(2).top - 32) < 1, 'the top row under the header')
      const end = scroller.clientHeight
      expect(Math.abs(box(51).bottom - end) < 1, `the bottom row ends the view (${box(51).bottom})`)
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Row pinning"
    @caption="City 3 is pinned at the top and City 7 at the bottom. Scroll the other rows."
  >
    <PinnedRows @label={{story.props.label}} />
  </Surface>
</template>
