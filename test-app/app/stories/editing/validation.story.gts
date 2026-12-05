// Validation: the Name column has a schema. An empty name keeps the editor open with the error,
// and nothing saves. Escape then cancels the edit.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { Badge } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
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

type OnSave = (rowId: string, columnId: string, value: unknown) => unknown

class ValidatedGrid extends Component<{ Args: { label: string; onSave: OnSave } }> {
  items = new EditableItems()
  @tracked saves = 0
  editing = new EditController({
    onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
      this.saves++
      this.args.onSave(row.id, columnId, value)
      return this.items.onCellEdit(row, columnId, value)
    },
  })

  <template>
    <Surface
      @caption="A name is required, and Qty must be a number. An invalid value does not commit."
    >
      <div><Badge @variant="secondary" data-saves={{this.saves}}>Saves: {{this.saves}}</Badge></div>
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
  name: 'Lattice/Editing/Validation',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  actions: createStoryActions({
    onSave: (rowId: string, columnId: string, value: unknown) =>
      `save ${rowId}/${columnId} = ${String(value)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('an empty name shows the error and keeps the editor open', async () => {
      const name = cell(element, 0, 'name')
      name.focus()
      await keyOn(name, 'Enter')
      await until(() => editorOpen(element), 'the editor opens')
      await fillIn(control(element), '  ')
      await keyOn(control(element), 'Enter')
      await until(
        () => element.querySelector('.lt-overlay [role="alert"]') !== null,
        'the error shows',
      )
      expect(
        query(element, '.lt-overlay [role="alert"]').textContent?.trim(),
        'A name is required',
        'the error text',
      )
      expect(control(element).getAttribute('aria-invalid'), 'true', 'aria-invalid')
      expect(query(element, '[data-saves]').dataset['saves'], '0', 'the saves')
    })
    await step('Escape cancels, and the cell keeps its value', async () => {
      await keyOn(control(element), 'Escape')
      await until(() => !editorOpen(element), 'the editor closes')
      expect(text(element, 0, 'name'), 'Item 0', 'the cell text')
    })
  },
}

export const template = <template>
  <ValidatedGrid @label={{story.props.label}} @onSave={{story.actions.onSave}} />
</template>
