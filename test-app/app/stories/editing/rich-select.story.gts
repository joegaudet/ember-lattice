// Rich select: the combobox editor with a filtered, virtualized list. Enter opens it on a cell,
// ArrowDown picks the next option, and Enter commits.
import Component from '@glimmer/component'
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController, RichSelect } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, until } from '../play.ts'
import { editFeatures } from 'test-app/editing/fixtures'
import { editorOpen, expect } from './helpers.ts'
import Surface from '../surface.gts'

interface Ticket {
  id: string
  title: string
  status: string
}

const STATUSES = ['open', 'held', 'closed']

const columns: Array<ColumnDef<typeof editFeatures, Ticket>> = [
  { id: 'title', header: 'Title', accessorKey: 'title' },
  {
    id: 'status',
    header: 'Status',
    accessorKey: 'status',
    meta: { lattice: { editor: RichSelect, options: STATUSES } },
  },
]

class RichSelectGrid extends Component<{ Args: { label: string } }> {
  data: Ticket[] = [
    { id: 'a', title: 'Fix the login', status: 'open' },
    { id: 'b', title: 'Write the docs', status: 'closed' },
  ]
  table = constructTable({
    features: editFeatures,
    columns,
    data: this.data,
    getRowId: (row: Ticket) => row.id,
  })
  editing = new EditController({
    onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
      this.data = this.data.map(d => (d.id === row.id ? { ...d, [columnId]: value } : d))
      this.table.setOptions(old => ({ ...old, data: this.data }))
      return Promise.resolve()
    },
  })

  <template>
    <Surface
      @caption="Press Enter on a status. Type to filter, use the arrow keys, and press Enter."
    >
      <div style="block-size: 200px">
        <LatticeGrid
          @table={{this.table}}
          @label={{@label}}
          @rowHeight={{32}}
          @editing={{this.editing}}
        />
      </div>
    </Surface>
  </template>
}

const statusCell = '.lt-body .lt-row[data-row-id="a"] > [data-column-id="status"]'

export const story = {
  name: 'Lattice/Editing/Rich select',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Tickets' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Enter opens the combobox on the current value', async () => {
      const target = query(element, statusCell)
      target.focus()
      await keyOn(target, 'Enter')
      await until(() => editorOpen(element), 'the combobox opens')
      const box = query(element, '.lt-overlay [role="combobox"]')
      expect(box.getAttribute('aria-label'), 'Status', 'the combobox label')
      const active = document.getElementById(box.getAttribute('aria-activedescendant') ?? '')
      expect(active?.textContent?.trim(), 'open', 'the active option')
    })
    await step('ArrowDown and Enter commit the next status', async () => {
      const box = query(element, '.lt-overlay [role="combobox"]')
      await keyOn(box, 'ArrowDown')
      await keyOn(box, 'Enter')
      await until(
        () => !editorOpen(element) && query(element, statusCell).textContent?.trim() === 'held',
        'the cell shows held',
      )
    })
  },
}

export const template = <template><RichSelectGrid @label={{story.props.label}} /></template>
