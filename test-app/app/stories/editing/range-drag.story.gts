// Scroll at the edge during a drag (ADR 0029): hold a range drag under the grid. The grid
// scrolls, and the range grows to the cell at the edge. The fill handle and a row drag scroll in
// the same way. The direction control shows RTL: there, the left edge is the inline end.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import Surface from '../surface.gts'
import { makeEditTable } from 'test-app/editing/fixtures'
import { cell } from './helpers.ts'

class RangeDragGrid extends Component<{ Args: { label: string; dir: string } }> {
  edit = makeEditTable(300)

  <template>
    <Surface @caption="Drag a range, and hold the pointer under the grid. The grid scrolls.">
      <div style="block-size: 300px">
        <LatticeGrid @table={{this.edit.table}} @label={{@label}} @rowHeight={{32}} dir={{@dir}} />
      </div>
    </Surface>
  </template>
}

/** The rows of the selected cells. */
const rangeRows = (root: HTMLElement) =>
  [...root.querySelectorAll('.lt-body [aria-selected="true"]')].map(el =>
    Number(el.closest('[role="row"]')?.getAttribute('aria-rowindex')),
  )

export const story = {
  name: 'Lattice/Editing/Range drag',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
    dir: { type: 'select', label: 'Direction', defaultValue: 'ltr', options: ['ltr', 'rtl'] },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a held drag under the grid scrolls and grows the range', async () => {
      const start = cell(element, 1, 'name')
      const box = query(element, '.lt-scroller').getBoundingClientRect()
      const from = start.getBoundingClientRect()
      const init = { bubbles: true, cancelable: true, button: 0, buttons: 1 }
      start.dispatchEvent(
        new MouseEvent('mousedown', { ...init, clientX: from.x + 5, clientY: from.y + 5 }),
      )
      const at = { clientX: box.x + 40, clientY: box.bottom + 60 }
      document.dispatchEvent(new MouseEvent('mousemove', { ...init, ...at }))
      await until(() => Math.max(...rangeRows(element)) > 20, 'the range reaches row 20', 300)
      document.dispatchEvent(new MouseEvent('mouseup', { ...init, ...at, buttons: 0 }))
    })
  },
}

export const template = <template>
  <RangeDragGrid @label={{story.props.label}} @dir={{story.props.dir}} />
</template>
