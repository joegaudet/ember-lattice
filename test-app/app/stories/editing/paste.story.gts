// The clipboard: a copy puts the selected range on the clipboard as TSV, and a paste parses each
// value with its column (Qty is a number) and writes the cells. The play function sends real
// ClipboardEvents with a DataTransfer, as the browser does on Ctrl+C and Ctrl+V.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, keyOn, until } from '../play.ts'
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
import { cell, clipboard, expect, text } from './helpers.ts'
import Surface from '../surface.gts'

class PasteGrid extends Component<{ Args: { label: string } }> {
  items = new EditableItems()
  editing = new EditController({ onCellEdit: this.items.onCellEdit })

  <template>
    <Surface @caption="Select cells and copy them, or paste rows of tab-separated values.">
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
  name: 'Lattice/Editing/Paste',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a copy puts the selected range on the clipboard as TSV', async () => {
      const name = cell(element, 0, 'name')
      name.focus()
      await keyOn(name, 'ArrowDown', { shiftKey: true })
      await keyOn(name, 'ArrowRight', { shiftKey: true })
      const { data, event } = await clipboard('copy')
      expect(event.defaultPrevented, true, 'the grid handles the copy')
      expect(data.getData('text/plain'), 'Item 0\t10\nItem 1\t20', 'the TSV')
    })
    await step('a paste of two rows writes Qty and Due', async () => {
      // A click makes a new one-cell selection, so the paste starts at Qty of row 2.
      await click(cell(element, 1, 'qty'))
      await clipboard('paste', '5\t2026-05-05\n6\t2026-06-06\n')
      await until(() => text(element, 2, 'due') === '2026-06-06', 'row 3 shows the new date')
      expect(
        [text(element, 1, 'qty'), text(element, 1, 'due'), text(element, 2, 'qty')],
        ['5', '2026-05-05', '6'],
        'the pasted cells',
      )
    })
  },
}

export const template = <template><PasteGrid @label={{story.props.label}} /></template>
