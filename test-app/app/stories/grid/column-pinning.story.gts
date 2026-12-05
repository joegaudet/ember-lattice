// Column pinning: Column 0 and Column 1 are pinned to the inline start and Column 42 to the
// inline end. They stay at the edges when the grid scrolls horizontally. `@pinned` gives the pin
// of a column in the first render.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, tick, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, expectTrue } from './helpers.ts'

const rows = demoRows(30)
const start = demoColumns(2)
const middle = demoColumns(42, 2)
const end = demoColumns(43, 42)

const near = (actual: number, expected: number, label: string) =>
  expectTrue(Math.abs(actual - expected) < 1, `${label} (${actual} vs ${expected})`)

export const story = {
  name: 'Lattice/Grid/Columns/Pinning',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the pinned cells have data-pinned', async () => {
      const head = (id: string) => query(element, `.lt-header-cell[data-column-id="${id}"]`)
      expectEqual(head('c0').getAttribute('data-pinned'), 'start', 'Column 0')
      expectEqual(head('c1').getAttribute('data-pinned'), 'start', 'Column 1')
      expectEqual(head('c42').getAttribute('data-pinned'), 'end', 'Column 42')
    })
    await step('after a scroll, the pinned columns stay at the edges', async () => {
      const scroller = query(element, '.lt-scroller')
      scroller.scrollLeft = 1500
      scroller.dispatchEvent(new Event('scroll'))
      await tick()
      const row = () => query(element, '.lt-body .lt-row[aria-rowindex="5"]')
      await until(() => row().querySelector('[aria-colindex="18"]') !== null, 'the range moves')
      const box = scroller.getBoundingClientRect()
      // A classic vertical scroll bar is at the inline end, inside the border box.
      const bar = ((scroller.offsetWidth - scroller.clientWidth) * box.width) / scroller.offsetWidth
      for (const r of [query(element, '.lt-header-row'), row()]) {
        const first = query(r, '[aria-colindex="1"]').getBoundingClientRect()
        const second = query(r, '[aria-colindex="2"]').getBoundingClientRect()
        const last = query(r, '[aria-colindex="43"]').getBoundingClientRect()
        near(first.left, box.left, 'Column 0 is at the inline start')
        near(second.left, first.right, 'Column 1 is next to Column 0')
        near(last.right, box.right - bar, 'Column 42 is at the inline end')
      }
      expectTrue(row().querySelector('[aria-colindex="3"]') === null, 'Column 2 left the range')
    })
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="Columns 0 and 1 are pinned to the start, and Column 42 to the end. Scroll to the side."
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      as |g|
    >
      {{#each start as |c|}}
        <g.Column
          @id={{c.id}}
          @label={{c.label}}
          @value={{c.value}}
          @size={{100}}
          @pinned="start"
        />
      {{/each}}
      {{#each middle as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @size={{100}} />
      {{/each}}
      {{#each end as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} @size={{100}} @pinned="end" />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
