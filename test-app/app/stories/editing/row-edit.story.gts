// Full-row edit: Enter opens one editor for each editable column over the row. Enter saves all
// fields as one undo step; Escape cancels all of them.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, keyOn, query, until } from '../play.ts'
import { makeEditTable } from 'test-app/editing/fixtures'
import { cell, expect, text } from './helpers.ts'
import Surface from '../surface.gts'

class RowEditGrid extends Component<{ Args: { label: string } }> {
  edit = makeEditTable()
  editing = new EditController({ onCellEdit: this.edit.onCellEdit, rowEdit: true })

  <template>
    <Surface @caption="Press Enter on a row to edit all its fields. Tab moves between the fields.">
      <div style="block-size: 300px">
        <LatticeGrid
          @table={{this.edit.table}}
          @label={{@label}}
          @rowHeight={{32}}
          @editing={{this.editing}}
        />
      </div>
    </Surface>
  </template>
}

const field = (column: string) =>
  `.lt-overlay .lt-row-editor [data-column-id="${column}"] .fw-control`
const rowEditorOpen = (root: HTMLElement) => root.querySelector('.lt-row-editor') !== null

export const story = {
  name: 'Lattice/Editing/Row edit',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Enter opens a field for each editable column', async () => {
      const qty = cell(element, 0, 'qty')
      qty.focus()
      await keyOn(qty, 'Enter')
      await until(() => rowEditorOpen(element), 'the row editor opens')
      expect(
        query(element, '.lt-row-editor').getAttribute('aria-label'),
        'Edit row 1',
        'the group label',
      )
      expect(element.querySelectorAll('.lt-row-editor-field').length, 5, 'the fields')
    })
    await step('Enter saves the name and the quantity together', async () => {
      await fillIn(query(element, field('name')), 'Bolt')
      await fillIn(query(element, field('qty')), '7')
      await keyOn(query(element, field('qty')), 'Enter')
      await until(
        () =>
          !rowEditorOpen(element) &&
          text(element, 0, 'name') === 'Bolt' &&
          text(element, 0, 'qty') === '7',
        'the row shows Bolt and 7',
      )
    })
  },
}

export const template = <template><RowEditGrid @label={{story.props.label}} /></template>
