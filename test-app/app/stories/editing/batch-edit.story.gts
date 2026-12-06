// Batch edit: edits stage as dirty cells and save nothing. "Save all" commits them together, and
// "Discard" drops them.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Badge, Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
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
import { cell, editCell, expect, text } from './helpers.ts'
import Surface, { Toolbar } from '../surface.gts'

type OnSave = (rowId: string, columnId: string, value: unknown) => unknown

class BatchGrid extends Component<{ Args: { label: string; onSave: OnSave } }> {
  items = new EditableItems()
  @tracked saves = 0
  editing = new EditController({
    batch: true,
    onCellEdit: (row: GridRow, columnId: string, value: unknown) => {
      this.saves++
      this.args.onSave(row.id, columnId, value)
      return this.items.onCellEdit(row, columnId, value)
    },
  })
  saveAll = () => void this.editing.commitAll()
  discard = () => this.editing.discard()

  <template>
    <Surface @caption="Edits stay on the page as unsaved changes until you save or discard them.">
      <Toolbar>
        <Button @size="sm" data-save-all {{on "click" this.saveAll}}>Save all</Button>
        <Button @variant="outline" @size="sm" data-discard {{on "click" this.discard}}>
          Discard
        </Button>
        <Badge @variant="secondary" data-dirty-count={{this.editing.dirtyCount}}>
          Unsaved:
          {{this.editing.dirtyCount}}
        </Badge>
        <Badge @variant="outline" data-saves={{this.saves}}>Saves: {{this.saves}}</Badge>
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
  name: 'Lattice/Editing/Batch edit',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  actions: createStoryActions({
    onSave: (rowId: string, columnId: string, value: unknown) =>
      `save ${rowId}/${columnId} = ${String(value)}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const data = (selector: string, key: string) => query(element, selector).dataset[key]
    await step('two edits stage as dirty cells, and nothing saves', async () => {
      await editCell(element, 0, 'name', 'First')
      await editCell(element, 1, 'qty', '99')
      await until(() => data('[data-dirty-count]', 'dirtyCount') === '2', 'two dirty cells')
      expect(cell(element, 0, 'name').hasAttribute('data-dirty'), true, 'the name is dirty')
      expect(cell(element, 1, 'qty').hasAttribute('data-dirty'), true, 'the qty is dirty')
      expect(data('[data-saves]', 'saves'), '0', 'the saves')
    })
    await step('Save all commits both cells', async () => {
      await click(query(element, '[data-save-all]'))
      await until(() => data('[data-saves]', 'saves') === '2', 'two saves')
      await until(() => data('[data-dirty-count]', 'dirtyCount') === '0', 'no dirty cells')
      expect([text(element, 0, 'name'), text(element, 1, 'qty')], ['First', '99'], 'the cells')
    })
    await step('Discard drops a staged edit', async () => {
      await editCell(element, 2, 'name', 'Gone')
      await click(query(element, '[data-discard]'))
      await until(() => text(element, 2, 'name') === 'Item 2', 'the name is back')
      expect(data('[data-saves]', 'saves'), '2', 'the saves')
    })
  },
}

export const template = <template>
  <BatchGrid @label={{story.props.label}} @onSave={{story.actions.onSave}} />
</template>
