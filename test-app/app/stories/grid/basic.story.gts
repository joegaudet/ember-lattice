// LatticeGrid: 1,000 rows and 12 columns, with a selection column and a pinned first column.
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'

const table = makeTable({
  rowCount: 1000,
  colCount: 12,
  before: [selectionColumn()],
  pinning: { start: ['__lattice_select', 'c0'], end: [] },
  groups: [{ header: 'Order', size: 3 }],
  lattice: { 0: { align: 'end' } },
})

export const story = {
  name: 'Lattice/Grid/Basic',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    density: {
      type: 'select',
      label: 'Density',
      defaultValue: 'normal',
      options: ['compact', 'normal', 'comfortable'],
    },
  }),
  actions: createStoryActions({
    onCellActivate: ({ row, column }: { row: { id: string }; column: { id: string } }) =>
      `activate ${row.id} ${column.id}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const header = query(element, '.lt-header-cell[data-column-id="c1"]')
    await step('a click on the header of Column 1 sorts it', async () => {
      header.click()
      await until(() => (header.getAttribute('aria-sort') ?? 'none') !== 'none', 'the sort')
    })
  },
}

export const template = <template>
  <div style="block-size: 400px; inline-size: 100%">
    <LatticeGrid
      @table={{table}}
      @label={{story.props.label}}
      @density={{story.props.density}}
      @onCellActivate={{story.actions.onCellActivate}}
    />
  </div>
</template>
