// Row selection with a checkbox column (`<g.SelectionColumn />`). A click on a checkbox selects
// the row and moves the focus to its cell, so the arrow keys work from there. The checkbox is not
// a tab stop. Each render makes a new grid.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { activePosition, bodyCell, expectEqual, tabStops } from './helpers.ts'

const rows = demoRows(10)
const columns = demoColumns(3)

export const story = {
  name: 'Lattice/Grid/Selection/Checkbox',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const checkbox = () => query(bodyCell(element, 3, 1), '[role="checkbox"]')
    const row = () => query(element, '.lt-body .lt-row[aria-rowindex="3"]')
    await step('the checkbox has a label and is not a tab stop', async () => {
      expectEqual(checkbox().getAttribute('aria-label'), 'Select row', 'aria-label')
      expectEqual(checkbox().getAttribute('tabindex'), '-1', 'tabindex')
      expectEqual(checkbox().getAttribute('aria-checked'), 'false', 'aria-checked')
      expectEqual(row().getAttribute('aria-selected'), 'false', 'aria-selected')
    })
    await step('a click selects the row and focuses its selection cell', async () => {
      await click(checkbox())
      await until(() => row().getAttribute('aria-selected') === 'true', 'the row is selected')
      expectEqual(checkbox().getAttribute('aria-checked'), 'true', 'aria-checked')
      await until(() => activePosition() === '3:1', 'the selection cell has the focus')
      expectEqual(tabStops(element), 1, 'one tab stop')
    })
    await step('ArrowRight moves on from the selection cell', async () => {
      await keyOn(document.activeElement ?? element, 'ArrowRight')
      await until(() => activePosition() === '3:2', 'the next cell has the focus')
    })
  },
}

export const template = <template>
  <Surface @height="360px" @caption="Click a checkbox to select its row.">
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      as |g|
    >
      <g.SelectionColumn />
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
