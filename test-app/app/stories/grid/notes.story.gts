// Notes: `@notes` marks the cells that have a note with `data-note`. The pointer on the cell or
// the focus shows the note in a `role="note"` element outside `role="grid"`.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { hover, query, tick, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { bodyCell, expectEqual, expectTrue } from './helpers.ts'

const rows = demoRows(20)
const columns = demoColumns(3)
const notes = {
  noteAt: (rowId: string, columnId: string) =>
    rowId === 'r1' && columnId === 'c1' ? 'Check this value' : undefined,
}

const note = (root: HTMLElement) => root.querySelector<HTMLElement>('.lt-note')

export const story = {
  name: 'Lattice/Grid/Notes',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const cell = () => bodyCell(element, 3, 2)
    await step('one cell has a note', async () => {
      expectEqual(element.querySelectorAll('.lt-cell[data-note]').length, 1, 'one marked cell')
      expectTrue(cell().hasAttribute('data-note'), 'the cell of row 1 and Column 1')
      expectEqual(note(element), null, 'no note shows')
    })
    await step('the pointer on the cell shows the note under it', async () => {
      await hover(cell())
      await until(() => note(element)?.textContent?.trim() === 'Check this value', 'the note')
      const el = query(element, '.lt-grid-root > .lt-note')
      expectEqual(el.getAttribute('role'), 'note', 'role')
      expectEqual(cell().getAttribute('aria-describedby'), el.id, 'aria-describedby')
      expectEqual(element.querySelector('[role="grid"] .lt-note'), null, 'outside the grid')
      const gap = el.getBoundingClientRect().top - cell().getBoundingClientRect().bottom
      expectTrue(Math.abs(gap) < 2, 'under the cell')
      const next = bodyCell(element, 4, 2)
      cell().dispatchEvent(new MouseEvent('mouseout', { bubbles: true, relatedTarget: next }))
      await tick()
      await until(() => note(element) === null, 'the note hides')
    })
    await step('the focus shows the note, and a move hides it', async () => {
      cell().focus()
      await until(() => note(element) !== null, 'the note shows')
      bodyCell(element, 4, 2).focus()
      await until(() => note(element) === null, 'the note hides')
    })
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="The cell of row 1 in Column 1 has a note. Point to it or focus it."
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      @notes={{notes}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
