// Column resize: drag the separator at the end of a header, or focus the separator and press
// ArrowRight or ArrowLeft to change the width by 10 px. A resize does not sort. `@resizable` and
// `@sortable` turn on the resize and the sort of a column. Each render makes a new grid.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { center, drag, keyOn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, headerCell, sortOf } from './helpers.ts'

const rows = demoRows(20)
const columns = demoColumns(4)

const HANDLE = '.lt-header-cell[data-column-id="c1"] .lt-resize-handle'
const valueNow = (root: HTMLElement) => query(root, HANDLE).getAttribute('aria-valuenow')

export const story = {
  name: 'Lattice/Grid/Columns/Resize',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the separator is a vertical separator with the width', async () => {
      const handle = query(element, HANDLE)
      expectEqual(handle.getAttribute('role'), 'separator', 'role')
      expectEqual(handle.getAttribute('aria-orientation'), 'vertical', 'orientation')
      expectEqual(handle.getAttribute('aria-label'), 'Resize Column 1', 'label')
      expectEqual(valueNow(element), '100', 'the start width')
    })
    await step('a pointer drag of 30 px makes the column 30 px wider', async () => {
      // The container can be scaled: a CSS px is this many pointer px.
      const ratio = headerCell(element, 'c1').getBoundingClientRect().width / 100
      const handle = query(element, HANDLE)
      const from = center(handle)
      await drag(handle, { x: from.x + 30 * ratio, y: from.y })
      await until(() => valueNow(element) === '130', 'aria-valuenow 130')
      expectEqual(headerCell(element, 'c1').offsetWidth, 130, 'the header width')
      expectEqual(sortOf(element, 'c1'), 'none', 'the drag does not sort')
    })
    await step('ArrowLeft and ArrowRight on the separator change the width by 10 px', async () => {
      const handle = query(element, HANDLE)
      handle.focus()
      await keyOn(handle, 'ArrowLeft')
      await keyOn(handle, 'ArrowLeft')
      await keyOn(handle, 'ArrowRight')
      await until(() => valueNow(element) === '120', 'aria-valuenow 120')
      expectEqual(document.activeElement === handle, true, 'the separator keeps the focus')
    })
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="Drag the separator at the end of a header, or focus it and use the arrow keys."
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column
          @id={{c.id}}
          @label={{c.label}}
          @value={{c.value}}
          @size={{100}}
          @sortable={{true}}
          @resizable={{true}}
        />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
