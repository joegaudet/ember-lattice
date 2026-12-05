// The fill handle: select two numbers and drag the handle down. The series goes on (5, 7, 9,
// 11, 13), as one undo step.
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
import { cell, dragFill, editCell, expect, text } from './helpers.ts'
import Surface from '../surface.gts'

class FillGrid extends Component<{ Args: { label: string } }> {
  items = new EditableItems(6)
  editing = new EditController({ onCellEdit: this.items.onCellEdit })

  <template>
    <Surface @caption="Select cells, then drag the small square at the corner of the range.">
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
  name: 'Lattice/Editing/Fill handle',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Items' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const qty = () => [0, 1, 2, 3, 4, 5].map(r => text(element, r, 'qty'))
    await step('a range of two numbers, 5 and 7, shows the fill handle', async () => {
      await editCell(element, 0, 'qty', '5')
      await editCell(element, 1, 'qty', '7')
      const first = cell(element, 0, 'qty')
      await click(first)
      await keyOn(first, 'ArrowDown', { shiftKey: true })
      await until(() => element.querySelector('.lt-fill-handle') !== null, 'the fill handle')
    })
    await step('a drag to row 5 extends the series', async () => {
      await dragFill(element, cell(element, 4, 'qty'))
      await until(() => text(element, 4, 'qty') === '13', 'row 5 shows 13')
      expect(qty(), ['5', '7', '9', '11', '13', '60'], 'the quantities')
    })
    await step('Ctrl+Z undoes the fill in one step', async () => {
      await keyOn(cell(element, 0, 'qty'), 'Z', { ctrlKey: true })
      await until(() => text(element, 4, 'qty') === '50', 'row 5 shows 50 again')
      expect(qty(), ['5', '7', '30', '40', '50', '60'], 'the quantities')
    })
  },
}

export const template = <template><FillGrid @label={{story.props.label}} /></template>
