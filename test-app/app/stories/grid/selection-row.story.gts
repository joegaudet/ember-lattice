// Row selection with the keyboard: Space toggles the row of the active cell, Shift+Space selects
// it, and Ctrl+A selects all rows. A selected row has `aria-selected="true"`. The badge counts the
// rows from `@onStateChange`. Each render makes a new grid.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridState } from '@ember-lattice/ember'
import { Badge } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { bodyCell, expectEqual } from './helpers.ts'

const rows = demoRows(6)
const columns = demoColumns(3)

class RowSelectionGrid extends Component<{ Args: { label: string } }> {
  @tracked count = 0

  onStateChange = (state: GridState) => {
    this.count = Object.keys(state['rowSelection'] ?? {}).length
  }

  <template>
    <Surface
      @caption="Focus a cell. Space selects its row, Shift+Space keeps it selected, and Ctrl+A selects all rows."
      @height="280px"
    >
      <:toolbar>
        <Badge @variant="secondary" data-test-count>{{this.count}} selected</Badge>
      </:toolbar>
      <:default>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{demoRowId}}
          @onStateChange={{this.onStateChange}}
          @label={{@label}}
          @rowHeight={{32}}
          as |g|
        >
          {{#each columns as |c|}}
            <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
          {{/each}}
        </LatticeGrid>
      </:default>
    </Surface>
  </template>
}

const selectedRows = (root: HTMLElement) =>
  Array.from(root.querySelectorAll('.lt-body .lt-row[aria-selected="true"]')).map(r =>
    r.getAttribute('data-row-id'),
  )
const badge = (root: HTMLElement) => query(root, '[data-test-count]').textContent?.trim()

export const story = {
  name: 'Lattice/Grid/Selection/Row',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const cell = () => bodyCell(element, 2, 2)
    await step('the grid is multiselectable', async () => {
      expectEqual(query(element, '.lt-grid').getAttribute('aria-multiselectable'), 'true', 'aria')
    })
    await step('Space selects the row, and Space again clears it', async () => {
      cell().focus()
      await keyOn(cell(), ' ')
      await until(() => selectedRows(element).join() === 'r0', 'row r0 is selected')
      expectEqual(badge(element), '1 selected', 'the badge')
      await keyOn(cell(), ' ')
      await until(() => selectedRows(element).length === 0, 'no row is selected')
    })
    await step('Shift+Space selects and does not clear', async () => {
      await keyOn(cell(), ' ', { shiftKey: true })
      await keyOn(cell(), ' ', { shiftKey: true })
      await until(() => selectedRows(element).join() === 'r0', 'row r0 stays selected')
    })
    await step('Ctrl+A selects all rows', async () => {
      await keyOn(cell(), 'a', { ctrlKey: true })
      await until(() => selectedRows(element).length === 6, 'six rows are selected')
      expectEqual(badge(element), '6 selected', 'the badge')
    })
  },
}

export const template = <template><RowSelectionGrid @label={{story.props.label}} /></template>
