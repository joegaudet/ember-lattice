// Popup edit: the Name column has `@editMode="popup"`, so it opens its editor under the cell,
// not over it.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, keyOn, query, until } from '../play.ts'
import {
  EditableItems,
  STATUSES,
  aNumber,
  codeOf,
  itemId,
  keepRanges,
  rangeFeatures,
  required,
  toNumber,
} from 'test-app/editing/fixtures'
import { cell, control, editorOpen, expect, text } from './helpers.ts'
import Surface from '../surface.gts'

class PopupEditGrid extends Component<{ Args: { label: string } }> {
  items = new EditableItems(5)
  editing = new EditController({ onCellEdit: this.items.onCellEdit })

  <template>
    <Surface @caption="The Name editor opens under the cell. Press Enter on a name to try it.">
      <div style="block-size: 300px">
        <LatticeGrid
          @data={{this.items.rows}}
          @getRowId={{itemId}}
          @features={{rangeFeatures}}
          @tableOptions={{keepRanges}}
          @label={{@label}}
          @rowHeight={{32}}
          @editing={{this.editing}}
          as |g|
        >
          <g.Column
            @id="name"
            @label="Name"
            @editor="input"
            @schema={{required}}
            @editMode="popup"
          />
          <g.Column
            @id="qty"
            @label="Qty"
            @editor="number"
            @schema={{aNumber}}
            @parse={{toNumber}}
            @align="end"
          />
          <g.Column @id="due" @label="Due" @editor="date" />
          <g.Column @id="status" @label="Status" @editor="select" @options={{STATUSES}} />
          <g.Column @id="done" @label="Done" @editor="checkbox" />
          <g.Column @id="code" @label="Code" @value={{codeOf}} />
        </LatticeGrid>
      </div>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Editing/Popup edit',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Enter opens the popup editor under the cell', async () => {
      const name = cell(element, 1, 'name')
      name.focus()
      await keyOn(name, 'Enter')
      await until(() => editorOpen(element), 'the editor opens')
      const editor = query(element, '.lt-overlay .lt-editor')
      expect(editor.dataset['ltEditMode'], 'popup', 'the edit mode')
      const top = editor.getBoundingClientRect().top
      const bottom = cell(element, 1, 'name').getBoundingClientRect().bottom
      if (Math.abs(top - bottom) >= 1) throw new Error('the editor is not under the cell')
    })
    await step('Enter commits the new name', async () => {
      await fillIn(control(element), 'Bolt')
      await keyOn(control(element), 'Enter')
      await until(
        () => !editorOpen(element) && text(element, 1, 'name') === 'Bolt',
        'the cell shows Bolt',
      )
    })
  },
}

export const template = <template><PopupEditGrid @label={{story.props.label}} /></template>
