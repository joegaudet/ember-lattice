// The active cell: a click on a cell makes it the active cell and the one tab stop. The arrow
// keys move it, and Enter calls `@onCellActivate`. Each render gets a new table.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumn, GridRow } from '@ember-lattice/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, press, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { activePosition, bodyCell, expectEqual, tabStops } from './helpers.ts'

type OnActivate = (target: { row: GridRow; column: GridColumn }) => unknown

class CellGrid extends Component<{ Args: { label: string; onCellActivate: OnActivate } }> {
  table = makeTable({ rowCount: 20, colCount: 4 })

  <template>
    <Surface
      @height="360px"
      @caption="Click a cell, then use the arrow keys. Enter activates the cell."
    >
      <LatticeGrid
        @table={{this.table}}
        @label={{@label}}
        @rowHeight={{32}}
        @onCellActivate={{@onCellActivate}}
      />
    </Surface>
  </template>
}

let activated: string[] = []

export const story = {
  name: 'Lattice/Grid/Selection/Cell',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  actions: createStoryActions({
    onCellActivate: ({ row, column }: { row: GridRow; column: GridColumn }) => {
      activated.push(`${row.id}/${column.id}`)
      return `activate ${row.id} ${column.id}`
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    activated = []
    await step('a click makes the cell the active cell and the one tab stop', async () => {
      const cell = bodyCell(element, 4, 2)
      await click(cell)
      await until(() => activePosition() === '4:2', 'the clicked cell has the focus')
      expectEqual(cell.getAttribute('tabindex'), '0', 'the tab stop')
      expectEqual(tabStops(element), 1, 'one tab stop')
    })
    await step('the arrow keys move the active cell and the tab stop', async () => {
      await press('ArrowDown')
      await press('ArrowRight')
      await until(() => activePosition() === '5:3', 'the cell below and to the right')
      expectEqual(bodyCell(element, 5, 3).getAttribute('tabindex'), '0', 'the new tab stop')
      expectEqual(tabStops(element), 1, 'one tab stop')
    })
    await step('Enter calls @onCellActivate with the row and the column', async () => {
      await press('Enter')
      await until(() => activated.length === 1, 'one call')
      expectEqual(activated, ['r3/c2'], 'the row and the column')
    })
  },
}

export const template = <template>
  <CellGrid @label={{story.props.label}} @onCellActivate={{story.actions.onCellActivate}} />
</template>
