// Column auto-size and flex: the columns "One" and "Two" have flex widths of 1 and 3, so they
// share the free width. A double click on a separator sizes that column to its content, and the
// button sizes the Name column. Each render gets a new table.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import { Button } from '@ember-joinery/ember'
import {
  columnResizingFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, tick, until } from '../play.ts'
import Surface from '../surface.gts'
import { expectTrue, headerCell } from './helpers.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  columnResizingFeature,
})

interface Item {
  name: string
  note: string
}

const items: Item[] = [
  { name: 'A', note: 'short' },
  { name: 'B', note: 'a much longer note that needs a wide column to show' },
  { name: 'C', note: 'medium note' },
]

class SizingGrid extends Component<{ Args: { label: string } }> {
  host = LatticeGrid.stateHost()
  table = constructTable({
    features,
    columns: [
      { id: 'name', header: 'Name', accessorKey: 'name', size: 240 },
      { id: 'note', header: 'Note', accessorKey: 'note', size: 60 },
      { id: 'one', header: 'One', accessorFn: () => '1', flex: 1 },
      { id: 'two', header: 'Two', accessorFn: () => '2', flex: 3 },
    ],
    data: items,
  })

  autoSizeName = () => this.host.autoSizeColumns(['name'])

  <template>
    <Surface
      @caption="One and Two share the free width, 1 to 3. Double-click a separator to fit a column to its content."
      @height="240px"
    >
      <:toolbar>
        <Button @variant="outline" @size="sm" {{on "click" this.autoSizeName}}>
          Fit the Name column
        </Button>
      </:toolbar>
      <:default>
        <LatticeGrid
          @table={{this.table}}
          @label={{@label}}
          @rowHeight={{32}}
          @stateHost={{this.host}}
        />
      </:default>
    </Surface>
  </template>
}

const width = (root: HTMLElement, id: string) => headerCell(root, id).offsetWidth
const free = (root: HTMLElement) =>
  query(root, '.lt-scroller').clientWidth - width(root, 'name') - width(root, 'note')
const flexFits = (root: HTMLElement) =>
  Math.abs(width(root, 'one') + width(root, 'two') - free(root)) <= 1

export const story = {
  name: 'Lattice/Grid/Columns/Auto-size and flex',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Notes' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the flex columns share the free width, 1 to 3', async () => {
      await until(() => flexFits(element), 'the flex columns fill the row')
      const one = width(element, 'one')
      const two = width(element, 'two')
      expectTrue(Math.abs(two - 3 * one) <= 3, `one to three (${one} and ${two})`)
    })
    await step('a double click on the Note separator fits the column to its content', async () => {
      const handle = query(element, '.lt-header-cell[data-column-id="note"] .lt-resize-handle')
      handle.dispatchEvent(new MouseEvent('dblclick', { bubbles: true, cancelable: true }))
      await tick()
      await until(() => width(element, 'note') > 200, 'the Note column grows')
      const cell = query(element, '.lt-body .lt-row[aria-rowindex="3"] > [data-column-id="note"]')
      expectTrue(cell.scrollWidth <= cell.clientWidth, 'the long note fits')
    })
    await step('the button fits the Name column to its content', async () => {
      const button = Array.from(element.querySelectorAll('button')).find(b =>
        b.textContent?.includes('Fit the Name column'),
      )
      if (!button) throw new Error('no button')
      await click(button)
      await until(() => width(element, 'name') < 120, 'the Name column shrinks')
    })
    await step('the flex columns take the width that the Name column gave back', async () => {
      await until(() => flexFits(element), 'the flex columns fill the row again')
    })
  },
}

export const template = <template><SizingGrid @label={{story.props.label}} /></template>
