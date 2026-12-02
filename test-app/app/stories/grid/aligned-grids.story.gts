// Aligned grids: a main grid and a totals grid share one `@aligned` handle. A column resize, a
// column order, a hidden column and the horizontal scroll go from one grid to the other. Each
// render gets new tables.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, tick, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'

class AlignedGrids extends Component<{ Args: { label: string } }> {
  main = makeTable({ rowCount: 50, colCount: 12 })
  totals = makeTable({ rowCount: 1, colCount: 12 })
  align = LatticeGrid.alignment()

  <template>
    <Surface
      @caption="The totals grid follows the main grid: resize a column or scroll to the side."
      @height="auto"
    >
      <div style="block-size: 240px">
        <LatticeGrid
          @table={{this.main}}
          @label={{@label}}
          @rowHeight={{32}}
          @aligned={{this.align}}
        />
      </div>
      <div style="block-size: 96px; margin-block-start: 8px">
        <LatticeGrid
          @table={{this.totals}}
          @label="Totals"
          @rowHeight={{32}}
          @aligned={{this.align}}
        />
      </div>
    </Surface>
  </template>
}

const MAIN = '[aria-label="Orders"]'
const TOTALS = '[aria-label="Totals"]'
const headWidth = (root: HTMLElement, grid: string, id: string) =>
  root.querySelector<HTMLElement>(`${grid} .lt-header-cell[data-column-id="${id}"]`)?.offsetWidth ??
  0
const scroller = (root: HTMLElement, grid: string) => query(root, `${grid} .lt-scroller`)

async function scrollTo(el: HTMLElement, left: number) {
  el.scrollLeft = left
  el.dispatchEvent(new Event('scroll'))
  await tick()
}

export const story = {
  name: 'Lattice/Grid/Aligned grids',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a keyboard resize in the main grid resizes the column in the totals', async () => {
      const handle = query(
        element,
        `${MAIN} .lt-header-cell[data-column-id="c1"] .lt-resize-handle`,
      )
      handle.focus()
      for (let i = 0; i < 4; i++) await keyOn(handle, 'ArrowRight')
      await until(() => headWidth(element, MAIN, 'c1') === 140, 'the main column is 140 px')
      await until(() => headWidth(element, TOTALS, 'c1') === 140, 'the totals column is 140 px')
    })
    await step('a horizontal scroll goes both ways', async () => {
      await scrollTo(scroller(element, MAIN), 300)
      await until(() => scroller(element, TOTALS).scrollLeft === 300, 'the totals scroll')
      await scrollTo(scroller(element, TOTALS), 120)
      await until(() => scroller(element, MAIN).scrollLeft === 120, 'the main grid scrolls')
    })
  },
}

export const template = <template><AlignedGrids @label={{story.props.label}} /></template>
