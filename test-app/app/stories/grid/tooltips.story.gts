// Tooltips: Column 1 has a tooltip. It shows when the pointer is on a cell or when the cell has
// the focus, and the cell names it with `aria-describedby`. Escape hides it.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { hover, keyOn, query, tick, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { bodyCell, expectEqual } from './helpers.ts'

const tooltip = (value: unknown) => `Value ${String(value)}`
// The play function ends with no tooltip, so all renders can share the table.
const table = makeTable({ rowCount: 20, colCount: 3, lattice: { 1: { tooltip } } })

const tip = (root: HTMLElement) => root.querySelector<HTMLElement>('.lt-tooltip')

export const story = {
  name: 'Lattice/Grid/Tooltips',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the pointer on a Column 1 cell shows its tooltip', async () => {
      const cell = bodyCell(element, 2, 2)
      await hover(cell)
      await until(() => tip(element)?.textContent?.trim() === 'Value 0:1', 'the tooltip')
      const el = query(element, '.lt-tooltip')
      expectEqual(el.getAttribute('role'), 'tooltip', 'role')
      expectEqual(cell.getAttribute('aria-describedby'), el.id, 'aria-describedby')
      expectEqual(element.querySelector('[role="grid"] .lt-tooltip'), null, 'outside the grid')
      cell.dispatchEvent(new MouseEvent('mouseout', { bubbles: true }))
      await tick()
      await until(() => tip(element) === null, 'the tooltip hides')
    })
    await step('the focus shows the tooltip, and Escape hides it', async () => {
      const cell = bodyCell(element, 3, 2)
      cell.focus()
      await until(() => tip(element)?.textContent?.trim() === 'Value 1:1', 'the tooltip')
      await keyOn(cell, 'Escape')
      await until(() => tip(element) === null, 'Escape hides it')
    })
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="Put the pointer on a cell of Column 1, or focus it, to see its tooltip."
  >
    <LatticeGrid @table={{table}} @label={{story.props.label}} @rowHeight={{32}} />
  </Surface>
</template>
