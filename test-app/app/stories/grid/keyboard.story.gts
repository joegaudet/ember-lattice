// The grid keys of the WAI-ARIA grid pattern: the arrow keys, Home and End, PageDown and PageUp,
// and Ctrl+Home and Ctrl+End through the virtual rows. The grid has one tab stop.
import { LatticeGrid } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, press, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { activePosition, bodyCell, expectEqual, expectTrue, tabStops } from './helpers.ts'

const rows = demoRows(1000)
const columns = demoColumns(4)

const rowOf = () => Number(activePosition().split(':')[0])

export const story = {
  name: 'Lattice/Grid/Keyboard',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the arrow keys, Home and End move the active cell', async () => {
      bodyCell(element, 2, 1).focus()
      await press('ArrowDown')
      await until(() => activePosition() === '3:1', 'ArrowDown')
      await press('ArrowRight')
      await until(() => activePosition() === '3:2', 'ArrowRight')
      await press('ArrowLeft')
      await press('ArrowLeft')
      await until(() => activePosition() === '3:1', 'ArrowLeft stops at the first column')
      await press('End')
      await until(() => activePosition() === '3:4', 'End')
      await press('Home')
      await until(() => activePosition() === '3:1', 'Home')
      await press('ArrowUp')
      await press('ArrowUp')
      await until(() => activePosition() === '1:1', 'ArrowUp goes to the header row')
      expectEqual(document.activeElement?.getAttribute('role'), 'columnheader', 'a header')
    })
    await step('PageDown and PageUp move by the rows in view', async () => {
      bodyCell(element, 2, 1).focus()
      await press('PageDown')
      await until(() => rowOf() > 5, 'PageDown moves down by a page')
      await press('PageUp')
      await until(() => activePosition() === '2:1', 'PageUp moves back')
    })
    await step('Ctrl+End and Ctrl+Home go to the last and the first cell', async () => {
      await keyOn(document.activeElement ?? element, 'End', { ctrlKey: true })
      await until(() => activePosition() === '1001:4', 'Ctrl+End')
      expectEqual(document.activeElement?.textContent?.trim(), '999:3', 'the last cell')
      await until(() => query(element, '.lt-scroller').scrollTop > 0, 'the grid scrolls')
      await keyOn(document.activeElement ?? element, 'Home', { ctrlKey: true })
      await until(() => activePosition() === '1:1', 'Ctrl+Home')
      expectTrue(tabStops(element) === 1, 'one tab stop')
    })
  },
}

export const template = <template>
  <Surface
    @height="360px"
    @caption="Focus a cell, then use the arrow keys, Home, End, PageUp and PageDown."
  >
    <LatticeGrid
      @data={{rows}}
      @getRowId={{demoRowId}}
      @label={{story.props.label}}
      @rowHeight={{32}}
      as |g|
    >
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </Surface>
</template>
