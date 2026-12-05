// Rich select: the combobox editor with a filtered, virtualized list. Enter opens it on a cell,
// ArrowDown picks the next option, and Enter commits.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController, RichSelect } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, query, until } from '../play.ts'
import { rangeFeatures } from 'test-app/editing/fixtures'
import { editorOpen, expect } from './helpers.ts'
import Surface from '../surface.gts'

interface Ticket {
  id: string
  title: string
  status: string
}

const STATUSES = ['open', 'held', 'closed']
const ticketId = (ticket: Ticket) => ticket.id

class RichSelectGrid extends Component<{ Args: { label: string } }> {
  @tracked tickets: Ticket[] = [
    { id: 'a', title: 'Fix the login', status: 'open' },
    { id: 'b', title: 'Write the docs', status: 'closed' },
  ]
  editing = new EditController({
    onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
      this.tickets = this.tickets.map(t => (t.id === row.id ? { ...t, [columnId]: value } : t))
      return Promise.resolve()
    },
  })

  <template>
    <Surface
      @caption="Press Enter on a status. Type to filter, use the arrow keys, and press Enter."
    >
      <div style="block-size: 200px">
        <LatticeGrid
          @data={{this.tickets}}
          @getRowId={{ticketId}}
          @features={{rangeFeatures}}
          @label={{@label}}
          @rowHeight={{32}}
          @editing={{this.editing}}
          as |g|
        >
          <g.Column @id="title" @label="Title" />
          <g.Column @id="status" @label="Status" @editor={{RichSelect}} @options={{STATUSES}} />
        </LatticeGrid>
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
