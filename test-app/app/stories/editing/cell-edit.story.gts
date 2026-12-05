// Cell edit with the built-in editors: Enter or F2 opens a Formwright control over the cell, a
// typed value goes in, and Enter commits it. Each render gets new data.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, keyOn, until } from '../play.ts'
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

type OnSave = (rowId: string, columnId: string, value: unknown) => unknown

class CellEditGrid extends Component<{ Args: { label: string; onSave: OnSave } }> {
  items = new EditableItems()
  editing = new EditController({
    onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
      this.args.onSave(row.id, columnId, value)
      return this.items.onCellEdit(row, columnId, value)
    },
  })

  <template>
    <Surface
      @caption="Press Enter or F2 on a cell, or type, to edit it. Enter commits, Escape cancels."
    >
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
          <g.Column @id="name" @label="Name" @editor="input" @schema={{required}} />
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
  name: 'Lattice/Editing/Cell edit',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  actions: createStoryActions({
    onSave: (rowId: string, columnId: string, value: unknown) =>
      `save ${rowId}/${columnId} = ${String(value)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Enter opens the editor, and Enter commits the typed name', async () => {
      const name = cell(element, 0, 'name')
      name.focus()
      await keyOn(name, 'Enter')
      await until(() => editorOpen(element), 'the editor opens')
      expect(control(element).value, 'Item 0', 'the editor value')
      await fillIn(control(element), 'Renamed')
      await keyOn(control(element), 'Enter')
      await until(
        () => !editorOpen(element) && text(element, 0, 'name') === 'Renamed',
        'the cell shows Renamed',
      )
    })
    await step('F2 opens the number editor, and Enter commits the new quantity', async () => {
      const qty = cell(element, 1, 'qty')
      qty.focus()
      await keyOn(qty, 'F2')
      await until(() => editorOpen(element), 'the editor opens')
      expect(control(element).type, 'number', 'the editor type')
      await fillIn(control(element), '77')
      await keyOn(control(element), 'Enter')
      await until(
        () => !editorOpen(element) && text(element, 1, 'qty') === '77',
        'the cell shows 77',
      )
    })
  },
}

export const template = <template>
  <CellEditGrid @label={{story.props.label}} @onSave={{story.actions.onSave}} />
</template>
