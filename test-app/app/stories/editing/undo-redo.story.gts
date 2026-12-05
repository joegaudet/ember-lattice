// Undo and redo: Ctrl+Z undoes an edit, and Ctrl+Shift+Z or Ctrl+Y redoes it. The Undo and Redo
// buttons call the same EditController methods.
import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, query, until } from '../play.ts'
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
import { cell, editCell, text } from './helpers.ts'
import Surface, { Toolbar } from '../surface.gts'

class UndoGrid extends Component<{ Args: { label: string } }> {
  items = new EditableItems()
  editing = new EditController({ onCellEdit: this.items.onCellEdit })
  undo = () => void this.editing.undo()
  redo = () => void this.editing.redo()

  <template>
    <Surface @caption="Edit a cell, then press Ctrl+Z to undo and Ctrl+Y to redo.">
      <Toolbar>
        <Button @variant="outline" @size="sm" data-undo {{on "click" this.undo}}>Undo</Button>
        <Button @variant="outline" @size="sm" data-redo {{on "click" this.redo}}>Redo</Button>
      </Toolbar>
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
  name: 'Lattice/Editing/Undo and redo',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const name = () => text(element, 0, 'name')
    await step('an edit changes the name', async () => {
      await editCell(element, 0, 'name', 'Changed')
      await until(() => name() === 'Changed', 'the name is Changed')
    })
    await step('Ctrl+Z undoes, and Ctrl+Shift+Z and Ctrl+Y redo', async () => {
      const at = cell(element, 1, 'name')
      await keyOn(at, 'Z', { ctrlKey: true })
      await until(() => name() === 'Item 0', 'undo')
      await keyOn(at, 'Z', { ctrlKey: true, shiftKey: true })
      await until(() => name() === 'Changed', 'Ctrl+Shift+Z redoes')
      await keyOn(at, 'Z', { ctrlKey: true })
      await until(() => name() === 'Item 0', 'undo again')
      await keyOn(at, 'Y', { ctrlKey: true })
      await until(() => name() === 'Changed', 'Ctrl+Y redoes')
    })
    await step('the Undo and Redo buttons do the same', async () => {
      await click(query(element, '[data-undo]'))
      await until(() => name() === 'Item 0', 'the Undo button')
      await click(query(element, '[data-redo]'))
      await until(() => name() === 'Changed', 'the Redo button')
    })
  },
}

export const template = <template><UndoGrid @label={{story.props.label}} /></template>
