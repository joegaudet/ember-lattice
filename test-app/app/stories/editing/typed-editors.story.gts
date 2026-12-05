// Typed editors: `@type` picks the editor of a column and parses the typed text. A number type
// gets a number input, an enum a select of the type labels, a boolean a checkbox, and a date the
// date input. `@editable` makes a typed column editable with the control of its type.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, until } from '../play.ts'
import { rangeFeatures } from 'test-app/editing/fixtures'
import { cell, control, editorOpen, expect, text } from './helpers.ts'
import { Tasks, booleanType, dateType, enumType, numberType, taskId } from './typed-fixtures.ts'
import Surface from '../surface.gts'

class TypedGrid extends Component<{ Args: { label: string } }> {
  tasks = new Tasks()
  editing = new EditController({ onCellEdit: this.tasks.onCellEdit })

  <template>
    <Surface
      @caption="Each column type gets its own editor: a number, a select, a checkbox and a date."
    >
      <div style="block-size: 200px">
        <LatticeGrid
          @data={{this.tasks.rows}}
          @getRowId={{taskId}}
          @features={{rangeFeatures}}
          @label={{@label}}
          @rowHeight={{32}}
          @editing={{this.editing}}
          as |g|
        >
          <g.Column @id="qty" @label="Qty" @type={{numberType}} @editable={{true}} />
          <g.Column @id="status" @label="Status" @type={{enumType}} @editable={{true}} />
          <g.Column @id="done" @label="Done" @type={{booleanType}} @editable={{true}} />
          <g.Column @id="due" @label="Due" @type={{dateType}} @editable={{true}} />
        </LatticeGrid>
      </div>
    </Surface>
  </template>
}

/** Opens the editor of a cell with Enter, and gives it to `check`, then presses Escape. */
async function inspect(root: HTMLElement, column: string, check: () => void) {
  const target = cell(root, 0, column)
  target.focus()
  await keyOn(target, 'Enter')
  await until(() => editorOpen(root), `the ${column} editor opens`)
  check()
  await keyOn(control(root), 'Escape')
  await until(() => !editorOpen(root), `the ${column} editor closes`)
}

export const story = {
  name: 'Lattice/Editing/Typed editors',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Tasks' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a typed key opens the number editor, and the type parses it', async () => {
      const qty = cell(element, 0, 'qty')
      qty.focus()
      await keyOn(qty, '7')
      await until(() => editorOpen(element), 'the editor opens')
      expect(control(element).type, 'number', 'the qty editor')
      await keyOn(control(element), 'Enter')
      await until(() => !editorOpen(element) && text(element, 0, 'qty') === '7', 'qty is 7')
    })
    await step('the enum, boolean and date types get their own controls', async () => {
      await inspect(element, 'status', () => {
        const options = [...element.querySelectorAll('.lt-overlay option')]
        expect(
          options.map(o => o.textContent?.trim()),
          ['', 'Open', 'On hold'],
          'the enum options',
        )
      })
      await inspect(element, 'done', () => {
        expect(control(element).type, 'checkbox', 'the boolean editor')
        expect(control(element).checked, true, 'the checkbox state')
      })
      await inspect(element, 'due', () => {
        expect(control(element).type, 'date', 'the date editor')
        expect(control(element).value, '2026-03-04', 'the date value')
      })
    })
  },
}

export const template = <template><TypedGrid @label={{story.props.label}} /></template>
